import '../api/geely_client.dart';
import '../api/features.dart';
import 'geo.dart';
import '../services/amap_service.dart';

DateTime? logTime(dynamic value) {
  final number = num.tryParse('$value');
  if (number != null && number.isFinite && number > 0) {
    return DateTime.fromMillisecondsSinceEpoch(
      (number < 100000000000 ? number * 1000 : number).round(),
    );
  }
  return DateTime.tryParse('$value');
}

double? logNumber(dynamic value) {
  final n = double.tryParse('$value');
  return n != null && n.isFinite && n >= 0 ? n : null;
}

dynamic firstLogValue(Json row, List<String> keys) {
  for (final key in keys) {
    if (row[key] != null && '${row[key]}'.isNotEmpty) return row[key];
  }
  return null;
}

Json normalizeDrivingLog(Json row) {
  final start = logTime(
    firstLogValue(row, ['start', 'startTime', 'tripStartTime']),
  );
  final end = logTime(firstLogValue(row, ['end', 'endTime', 'tripEndTime']));
  final duration =
      logNumber(row['duration']) ??
      logNumber(row['drivingTime']) ??
      (logNumber(row['durationMinutes']) != null
          ? logNumber(row['durationMinutes'])! * 60
          : start != null && end != null && !end.isBefore(start)
          ? end.difference(start).inSeconds.toDouble()
          : null);
  final distance = logNumber(
    firstLogValue(row, [
      'traveledDistance',
      'distance',
      'tripDistance',
      'mileage',
    ]),
  );
  return {
    ...row,
    'id': firstLogValue(row, ['tripId', 'journeyId', 'id']),
    'start': start?.toIso8601String(),
    'end': end?.toIso8601String(),
    'startName':
        firstLogValue(row, ['startName', 'startAddress', 'tripStartAddr']) ??
        '起点地址未提供',
    'endName':
        firstLogValue(row, ['endName', 'endAddress', 'tripEndAddr']) ??
        '终点地址未提供',
    'distance': distance,
    'duration': duration,
    'avgSpeed':
        logNumber(
          firstLogValue(row, ['calAvgSpeed', 'avgSpeed', 'averageSpeed']),
        ) ??
        (duration != null && duration > 0 && distance != null
            ? distance * 3600 / duration
            : null),
    'points': normalizeLogPoints(row['points'] ?? row['trackPoints'] ?? []),
    'fuelConsumption': logNumber(
      firstLogValue(row, [
        'fuelConsumption',
        'avgFuelConsumption',
        'averageFuelConsumption',
      ]),
    ),
  };
}

List<Json> normalizeLogPoints(dynamic raw) {
  final source = raw is Map
      ? raw['trackpoints'] ??
            raw['trackPoints'] ??
            raw['points'] ??
            raw['list'] ??
            raw['data'] ??
            []
      : raw;
  final rows = source is List ? source : objectList(source);
  final result = <Json>[];
  for (final item in rows) {
    if (item is! Map) continue;
    var lat = double.tryParse('${item['lat'] ?? item['latitude']}');
    var lon = double.tryParse(
      '${item['lon'] ?? item['lng'] ?? item['longitude']}',
    );
    // Official journal coordinates are milliseconds of arc, verified against
    // the actual trip endpoints. Only decode this explicit official shape.
    if (item['lat'] == null &&
        item['latitude'] != null &&
        lat != null &&
        lon != null &&
        lat.isFinite &&
        lon.isFinite &&
        (lat.abs() > 3600000 || lon.abs() > 3600000)) {
      lat /= 3600000;
      lon /= 3600000;
    }
    if (lat == null ||
        lon == null ||
        !lat.isFinite ||
        !lon.isFinite ||
        lat.abs() > 90 ||
        lon.abs() > 180 ||
        (lat == 0 && lon == 0)) {
      continue;
    }
    // Named lat/lon points are the app's existing GCJ-02 representation. Official
    // latitude/longitude reports are GPS unless their coordinate flag says GCJ.
    final gcj =
        item['lat'] != null ||
        ['1', 'true'].contains('${item['marsCoordinates']}'.toLowerCase());
    final point = gcj ? GeoPoint(lat, lon) : GeoPoint.fromGps(lat, lon);
    result.add({
      ...point.json(),
      'time': item['time'] ?? item['timestamp'] ?? item['systemTime'],
      'speed': logNumber(item['speed']),
    });
  }
  if (result.length > 1 && result.every((p) => logTime(p['time']) != null)) {
    result.sort((a, b) => logTime(a['time'])!.compareTo(logTime(b['time'])!));
  }
  return result;
}

String logDuration(dynamic value) {
  final seconds = logNumber(value)?.round();
  if (seconds == null) return '—';
  final hours = seconds ~/ 3600,
      mins = seconds % 3600 ~/ 60,
      secs = seconds % 60;
  return '${hours > 0 ? '$hours小时' : ''}$mins分$secs秒';
}

String logMetric(dynamic value, {int digits = 1}) =>
    logNumber(value)?.toStringAsFixed(digits) ?? '—';

String logDurationShort(dynamic value) {
  final seconds = logNumber(value)?.round();
  if (seconds == null) return '—';
  if (seconds < 60) return '$seconds秒';
  final hours = seconds ~/ 3600, mins = seconds % 3600 ~/ 60;
  return hours > 0 ? '$hours时$mins分' : '$mins分';
}

Future<Json> drivingAddresses(AmapService service, Json trip) async {
  final points = normalizeLogPoints(
    trip['points'] ?? trip['trackPoints'] ?? [],
  );
  if (points.isEmpty) return {};
  final result = <String, dynamic>{};
  final work = <Future<void>>[];
  for (final entry in {
    'startName': points.first,
    'endName': points.last,
  }.entries) {
    if (trip[entry.key] != null && !'${trip[entry.key]}'.contains('地址未提供')) {
      continue;
    }
    work.add(() async {
      try {
        result[entry.key] = await service.address(
          (entry.value['lat'] as num).toDouble(),
          (entry.value['lon'] as num).toDouble(),
        );
      } catch (_) {}
    }());
  }
  await Future.wait(work);
  return result;
}
