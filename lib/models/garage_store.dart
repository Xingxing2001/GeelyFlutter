import 'dart:convert';
import 'dart:math' as math;
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../api/geely_client.dart';
import 'geo.dart';
import 'fuel_ledger.dart';

class GarageStore extends ChangeNotifier {
  final FlutterSecureStorage storage;
  String? _key;
  int _generation = 0;
  Future<void> _storageTail = Future.value();
  Future<T> _queued<T>(Future<T> Function() action) {
    final task = _storageTail.then((_) => action());
    _storageTail = task.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return task;
  }

  String? get accountKey => _key;
  Json data = {};
  GarageStore(this.storage);
  Future<void> open(String account) async {
    final generation = ++_generation;
    _key = 'garage_v1_${sha256.convert(utf8.encode(account))}';
    final key = _key!;
    final raw = await _queued(() => storage.read(key: key));
    if (generation != _generation) return;
    data = raw == null ? {} : Map<String, dynamic>.from(jsonDecode(raw));
    notifyListeners();
  }

  Future<void> save() async {
    final key = _key, generation = _generation;
    if (key != null) {
      await _queued(() async {
        if (generation != _generation || key != _key) return;
        await storage.write(key: key, value: jsonEncode(data));
      });
    }
    notifyListeners();
  }

  void close() {
    _generation++;
    _key = null;
    data = {};
    notifyListeners();
  }

  Future<void> clear() async {
    _generation++;
    final key = _key;
    _key = null;
    data = {};
    notifyListeners();
    if (key != null) await _queued(() => storage.delete(key: key));
  }

  bool preference(String name, {bool fallback = false}) =>
      (data['prefs']?[name] as bool?) ?? fallback;
  Future<void> setPreference(String name, bool value) async {
    data['prefs'] ??= <String, dynamic>{};
    data['prefs'][name] = value;
    await save();
  }

  bool notificationRead(String vin, String id, String revision) {
    final all = data['notificationReads'];
    final vehicle = all is Map ? all[vin] : null;
    return vehicle is Map && vehicle[id] == revision;
  }

  Future<void> markNotificationsRead(
    String vin,
    Map<String, String> revisions,
  ) async {
    if (accountKey == null || vin.isEmpty || revisions.isEmpty) return;
    final generation = _generation;
    final key = _key!;
    await _queued(() async {
      if (generation != _generation || key != _key) return;
      final old = data['notificationReads'];
      final all = old is Map
          ? Map<String, dynamic>.from(old)
          : <String, dynamic>{};
      final before = all[vin] is Map
          ? Map<String, dynamic>.from(all[vin])
          : <String, dynamic>{};
      final next = <String, dynamic>{
        ...all,
        vin: <String, dynamic>{...before, ...revisions},
      };
      data['notificationReads'] = next;
      try {
        await storage.write(key: key, value: jsonEncode(data));
      } catch (_) {
        if (_generation == generation &&
            identical(data['notificationReads'], next)) {
          if (old == null) {
            data.remove('notificationReads');
          } else {
            data['notificationReads'] = old;
          }
          notifyListeners();
        }
        rethrow;
      }
    });
    if (generation == _generation && key == _key) notifyListeners();
  }

  List<Json> records(String bucket, String vin) =>
      ((data[bucket] as List?) ?? [])
          .whereType<Map>()
          .where((e) => e['vin'] == vin)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
  Future<Json> upsert(String bucket, String vin, Json record) async {
    final list = (data[bucket] as List?) ?? [];
    final row = {
      ...record,
      'vin': vin,
      'id': record['id'] ?? DateTime.now().microsecondsSinceEpoch.toString(),
    };
    list.removeWhere((e) => e['id'] == row['id']);
    list.insert(0, row);
    data[bucket] = list;
    await save();
    return row;
  }

  Future<void> remove(String bucket, String id) async {
    (data[bucket] as List?)?.removeWhere((e) => e['id'] == id);
    await save();
  }

  Future<void> cacheVehicle(Json car, Json status) async {
    final generation = _generation;
    data['snapshot'] = {
      'car': car,
      'status': status,
      'savedAt': DateTime.now().toIso8601String(),
    };
    FuelLedger.observe(data, '${car["vin"]}', status);
    if (generation != _generation) return;
    await evaluateMaintenance('${car['vin']}', status);
    if (generation != _generation) return;
    await evaluateFences('${car['vin']}', status);
    if (generation != _generation) return;
    await save();
  }

  List<Json> fuelEvents(String vin) =>
      records('fuelEvents', vin).where((e) => e['recordId'] == null).toList();
  Future<void> markFuelPrompted(String vin, String id) async {
    final generation = _generation;
    final event = (data['fuelEvents'] as List? ?? [])
        .where((e) => e['vin'] == vin && e['id'] == id)
        .firstOrNull;
    if (event == null) return;
    final old = event['prompted'];
    event['prompted'] = true;
    try {
      await save();
    } catch (_) {
      if (generation == _generation && event['prompted'] == true) {
        for (final current in (data['fuelEvents'] as List? ?? [])) {
          if (current['id'] == id &&
              current['vin'] == vin &&
              current['recordId'] == null) {
            current['prompted'] = old;
          }
        }
        notifyListeners();
      }
      rethrow;
    }
  }

  Future<Json> saveFuel(String vin, Json record, {String? eventId}) async {
    final scope = accountKey, generation = _generation;
    if (scope == null) throw StateError('请先登录');
    final list = records('fuelLogs', vin);
    final existing = eventId == null
        ? null
        : list.where((r) => r['eventId'] == eventId).firstOrNull;
    final id =
        existing?['id'] ??
        record['id'] ??
        DateTime.now().microsecondsSinceEpoch.toString();
    final oldRow = list.where((r) => r['id'] == id).firstOrNull;
    final row = {...record, 'id': id, 'vin': vin, 'eventId': ?eventId};
    final all = List<dynamic>.from(data['fuelLogs'] ?? [])
      ..removeWhere((r) => r['id'] == id);
    all.insert(0, row);
    final oldEvent = (data['fuelEvents'] as List? ?? [])
        .where((e) => e['vin'] == vin && e['id'] == eventId)
        .firstOrNull;
    final oldRecordId = oldEvent?['recordId'];
    final events = [
      for (final e in (data['fuelEvents'] as List? ?? []))
        {
          ...Map<String, dynamic>.from(e),
          if (e['vin'] == vin && e['id'] == eventId) 'recordId': id,
        },
    ];
    data = {...data, 'fuelLogs': all, 'fuelEvents': events};
    final key = _key!;
    try {
      await _queued(() async {
        if (generation != _generation || scope != accountKey) {
          throw StateError('账号已变更');
        }
        try {
          await storage.write(key: key, value: jsonEncode(data));
        } catch (_) {
          if (generation == _generation &&
              (data['fuelLogs'] as List? ?? []).any((e) => identical(e, row))) {
            final restored = List<dynamic>.from(data['fuelLogs'] ?? [])
              ..removeWhere((e) => identical(e, row));
            if (oldRow != null) restored.add(oldRow);
            data['fuelLogs'] = restored;
            for (final e in (data['fuelEvents'] as List? ?? [])) {
              if (e['vin'] == vin &&
                  e['id'] == eventId &&
                  e['recordId'] == id) {
                if (oldRecordId == null) {
                  e.remove('recordId');
                } else {
                  e['recordId'] = oldRecordId;
                }
              }
            }
          }
          rethrow;
        }
      });
    } finally {
      notifyListeners();
    }
    return row;
  }

  static double distance(double lat, double lon, double a, double b) {
    const radius = 6371000.0;
    final dlat = (a - lat) * math.pi / 180, dlon = (b - lon) * math.pi / 180;
    final q =
        math.sin(dlat / 2) * math.sin(dlat / 2) +
        math.cos(lat * math.pi / 180) *
            math.cos(a * math.pi / 180) *
            math.sin(dlon / 2) *
            math.sin(dlon / 2);
    return 2 *
        radius *
        math.atan2(math.sqrt(q), math.sqrt((1 - q).clamp(0, 1)));
  }

  Future<void> evaluateMaintenance(String vin, Json status) async {
    if (!preference('maintenanceAlerts')) {
      return;
    }
    final maintenance = status['additionalMaintenanceStatus'];
    final days = double.tryParse('${maintenance?['daysToService']}'),
        km = double.tryParse('${maintenance?['distanceToService']}');
    final due =
        (days != null &&
            days >= 0 &&
            days < 65535 &&
            days <= (data['maintenanceDays'] as num? ?? 30)) ||
        (km != null &&
            km >= 0 &&
            km < 65535 &&
            km <= (data['maintenanceKm'] as num? ?? 1000));
    data['maintenanceSeen'] ??= <String, dynamic>{};
    if (due && data['maintenanceSeen'][vin] != true) {
      final rows = (data['notices'] as List?) ?? [];
      rows.insert(0, {
        'id': DateTime.now().microsecondsSinceEpoch.toString(),
        'vin': vin,
        'title': '保养提醒',
        'content': '车辆最近上报的保养剩余天数或里程已达到你设置的提醒条件。',
        'time': status['updateTime'],
        'detectedAt': DateTime.now().toIso8601String(),
      });
      data['notices'] = rows.take(200).toList();
    }
    data['maintenanceSeen'][vin] = due;
  }

  Future<void> evaluateFences(String vin, Json status) async {
    final point = GeoPoint.vehicle(status);
    final trust = status['basic']?['position']?['posCanBeTrusted']?.toString();
    if (point == null || ['false', '0'].contains(trust)) {
      return;
    }
    final lat = point.lat, lon = point.lon;
    data['fenceInside'] ??= <String, dynamic>{};
    final inside = Map<String, dynamic>.from(data['fenceInside']);
    for (final f in records('fences', vin).where((f) => f['enabled'] == true)) {
      if (f['lat'] is! num || f['lon'] is! num) {
        continue;
      }
      final isInside =
          distance(
            lat,
            lon,
            (f['lat'] as num).toDouble(),
            (f['lon'] as num).toDouble(),
          ) <=
          (f['radius'] as num);
      final before = inside[f['id']];
      final stamp = '${status['updateTime'] ?? ''}';
      if (before is Map &&
          before['value'] != isInside &&
          before['stamp'] != stamp &&
          preference('fenceAlerts', fallback: true)) {
        final event = isInside ? '进入' : '离开';
        if ((isInside && f['enter'] != false) ||
            (!isInside && f['exit'] != false)) {
          final list = (data['fenceEvents'] as List?) ?? [];
          list.insert(0, {
            'id': DateTime.now().microsecondsSinceEpoch.toString(),
            'vin': vin,
            'fenceId': f['id'],
            'name': f['name'],
            'event': event,
            'time': stamp,
            'detectedAt': DateTime.now().toIso8601String(),
            'lat': lat,
            'lon': lon,
          });
          data['fenceEvents'] = list.take(200).toList();
        }
      }
      inside[f['id']] = {'value': isInside, 'stamp': stamp};
    }
    data['fenceInside'] = inside;
  }
}
