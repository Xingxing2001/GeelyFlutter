import 'package:flutter/foundation.dart';
import '../api/geely_client.dart';
import '../api/features.dart';
import '../services/amap_service.dart';
import 'garage_store.dart';
import 'geo.dart';
import 'appearance_store.dart';
import 'driving_log.dart';
import 'real_fuel.dart';

class VehicleControlNotice {
  final String message, vin;
  final String? accountKey;
  final int generation;
  final bool? success;
  const VehicleControlNotice(
    this.message,
    this.vin,
    this.accountKey,
    this.generation,
    this.success,
  );
}

class AppState extends ChangeNotifier {
  final GeelyClient client;
  bool starting = true, busy = false;
  String? controlJob;
  VehicleControlNotice? controlNotice;
  void announceControl(String message, {bool? success}) {
    controlNotice = VehicleControlNotice(
      message,
      vin,
      garage.accountKey,
      authGeneration,
      success,
    );
    notifyListeners();
  }

  bool loginNoticePending = false;
  String? authNotice;
  int authGeneration = 0;
  int _epoch = 0;
  void _clearVehicle() {
    profile = {};
    recentTrips = [];
    _tripsVin = _tripsTriedVin = _colorTriedVin = null;
    _tripsTried = null;
    profileLoading = false;
    cars = [];
    selected = null;
    status = {};
    capability = {};
    capabilityError = null;
    address = '暂无定位数据';
    cached = false;
    fetchedAt = null;
    controlJob = null;
    controlNotice = null;
    busy = false;
    loginNoticePending = false;
    error = null;
  }

  void sessionExpired() {
    _epoch++;
    authGeneration++;
    _clearVehicle();
    garage.close();
    authNotice = '登录已过期，请重新登录';
    notifyListeners();
  }

  bool _valid(int epoch) => epoch == _epoch && loggedIn;
  void handleError(Object e) {
    if (e is GeelyException && e.expired) client.expire();
  }

  bool get controlBusy => controlJob != null;
  String? error;
  List<Json> cars = [];
  Json? selected;
  Json status = {};
  Json profile = {};
  bool profileLoading = false;
  String? get nickname {
    final name =
        profile['name'] ??
        profile['nickName'] ??
        profile['nickname'] ??
        profile['userName'];
    return name is String && name.trim().isNotEmpty ? name.trim() : null;
  }

  String? get avatarUrl {
    final raw =
        profile['avatar'] ??
        profile['headPortrait'] ??
        profile['avatarUrl'] ??
        profile['headImg'];
    final uri = Uri.tryParse('$raw');
    return uri?.scheme == 'https' && uri!.host.isNotEmpty ? '$raw' : null;
  }

  Future<void> loadProfile() async {
    final car = selected, epoch = _epoch;
    if (car == null || profileLoading || !loggedIn) return;
    profileLoading = true;
    try {
      final result = await client.userProfile(car);
      if (_valid(epoch)) profile = result;
    } catch (e) {
      if (_valid(epoch)) handleError(e);
    } finally {
      if (epoch == _epoch) profileLoading = false;
      notifyListeners();
    }
  }

  late final GarageStore garage;
  late final AppearanceStore appearance;
  final AmapService amap;
  Json capability = {};
  String? capabilityError;
  String address = '正在获取地址';
  bool cached = false;
  DateTime? fetchedAt;
  AppState(this.client, {AppearanceStore? appearance, AmapService? amap})
    : amap = amap ?? AmapService() {
    client.onSessionExpired = sessionExpired;
    garage = GarageStore(client.storage)..addListener(notifyListeners);
    this.appearance = appearance ?? AppearanceStore(storage: client.storage);
    this.appearance.addListener(notifyListeners);
  }
  bool get isDriving {
    final speed = double.tryParse('${status['basic']?['speed']}');
    return speed != null && speed.isFinite && speed > 0;
  }

  bool get remoteBlocked =>
      isDriving || controlBusy || !loggedIn || selected == null;
  Map<String, dynamic> get carAppearance {
    final raw = garage.data['carAppearance']?[vin];
    return raw is Map ? Map<String, dynamic>.from(raw) : {};
  }

  String get carReportKey => [
    status['updateTime'],
    status['basic']?['speed'],
    for (final k in [
      'winPosDriver',
      'winPosPassenger',
      'winPosDriverRear',
      'winPosPassengerRear',
    ])
      status['climateStatus']?[k],
    status['runningStatus']?['loBeam'],
    status['runningStatus']?['hiBeam'],
    status['drivingSafetyStatus']?['engineHoodOpenStatus'],
    status['drivingSafetyStatus']?['trunkOpenStatus'],
  ].map((v) => '$v').join('|');
  Future<void> setCarAppearance(Map<String, dynamic> view) async {
    final epoch = _epoch, carVin = vin;
    if (!_valid(epoch) || carVin.isEmpty) return;
    final old = carAppearance, next = Map<String, dynamic>.from(view);
    garage.data['carAppearance'] = {
      ...?(garage.data['carAppearance'] as Map?),
      carVin: next,
    };
    try {
      await garage.save();
    } catch (_) {
      if (_valid(epoch) &&
          identical(garage.data['carAppearance']?[carVin], next)) {
        garage.data['carAppearance'][carVin] = old;
        notifyListeners();
      }
      rethrow;
    }
  }

  String get vin => '${selected?['vin'] ?? ''}';
  GeoPoint? get point => GeoPoint.vehicle(status);
  String get plate => garage.preference('maskPlate')
      ? '车牌已隐藏'
      : '${selected?['plateNo'] ?? '—'}';
  bool supported(List<String> codes) => codes.any((k) {
    final v = capability[k]?.toString().toLowerCase();
    return v != null && !['n', 'false', '0', 'none', ''].contains(v);
  });
  Future<void> loadAddress() async {
    final p = point;
    final requestedVin = vin;
    final epoch = _epoch;
    if (p == null) {
      address = '暂无定位数据';
      notifyListeners();
      return;
    }
    try {
      final result = await amap.address(p.lat, p.lon);
      if (_valid(epoch) && vin == requestedVin) {
        address = result;
      }
    } catch (_) {
      if (_valid(epoch) && vin == requestedVin) {
        address = '地址解析暂不可用';
      }
    }
    notifyListeners();
  }

  /// Official trips, newest first, covering about the last 500 km.
  List<Json> recentTrips = [];
  String? _tripsVin, _tripsTriedVin, _colorTriedVin;
  DateTime? _tripsTried;
  RealFuel? get realFuel {
    final m = status['additionalMaintenanceStatus'];
    return RealFuel.of(
      fuelLogs: garage.records('fuelLogs', vin),
      trips: _tripsVin == vin ? recentTrips : const [],
      odometer: double.tryParse('${m is Map ? m['odometer'] : null}'),
      unlogged: [
        for (final e in garage.fuelEvents(vin))
          ?double.tryParse('${e['odometer']}'),
      ],
    );
  }

  /// At most every ten minutes per car, and not while it is moving.
  Future<void> loadRecentTrips() async {
    final car = selected, epoch = _epoch, now = DateTime.now();
    if (car == null || !loggedIn || isDriving) return;
    if (_tripsTriedVin == vin &&
        _tripsTried != null &&
        now.difference(_tripsTried!) < const Duration(minutes: 10)) {
      return;
    }
    _tripsTriedVin = vin;
    _tripsTried = now;
    bool current() => _valid(epoch) && vin == car['vin'];
    try {
      final trips = <Json>[];
      var km = 0.0;
      for (var page = 1; page <= 5 && km < RealFuel.window; page++) {
        final raw = objectList(await client.drivingLogs(car, page: page));
        if (!current()) {
          // Another car took over; this one may try again at once.
          if (_tripsTriedVin == car['vin']) _tripsTried = null;
          return;
        }
        for (final r in raw.map(normalizeDrivingLog)) {
          if (trips.any((t) => t['id'] != null && t['id'] == r['id'])) continue;
          trips.add(r);
          km += logNumber(r['distance']) ?? 0;
        }
        if (raw.length < 20) break;
      }
      trips.sort((a, b) => '${b['start']}'.compareTo('${a['start']}'));
      recentTrips = trips;
      _tripsVin = vin;
      notifyListeners();
    } catch (e) {
      if (_valid(epoch)) handleError(e);
    }
  }

  /// Official paint name. The vehicle list may omit it; the details have it.
  String get colorName {
    final listed = '${selected?['colorName'] ?? ''}'.trim();
    if (listed.isNotEmpty) return listed;
    final known = garage.data['carColors'];
    return '${known is Map ? known[vin] ?? '' : ''}'.trim();
  }

  Future<void> loadColor() async {
    final car = selected, epoch = _epoch;
    if (car == null ||
        !loggedIn ||
        colorName.isNotEmpty ||
        _colorTriedVin == vin) {
      return;
    }
    final carVin = vin;
    _colorTriedVin = carVin;
    try {
      final name = '${(await client.vehicleDetails(car))['colorName'] ?? ''}'
          .trim();
      if (!_valid(epoch) || name.isEmpty) return;
      garage.data['carColors'] = {
        if (garage.data['carColors'] is Map) ...garage.data['carColors'] as Map,
        carVin: name,
      };
      await garage.save();
      if (_valid(epoch) && vin == carVin) notifyListeners();
    } catch (e) {
      if (!_valid(epoch)) return;
      if (_colorTriedVin == carVin) _colorTriedVin = null;
      handleError(e);
    }
  }

  Future<void> loadCapabilities() async {
    final car = selected;
    final epoch = _epoch;
    if (car == null) {
      return;
    }
    try {
      final result = await client.capabilities(car);
      if (_valid(epoch) && vin == car['vin']) {
        capability = result;
        capabilityError = null;
      }
    } catch (e) {
      if (_valid(epoch)) handleError(e);
      if (_valid(epoch)) capabilityError = '$e';
    }
    notifyListeners();
  }

  bool get loggedIn => client.loggedIn;
  String get phone => client.phone;
  Future<void> initialize() async {
    try {
      await appearance.initialize();
      await client.initialize();
      await amap.initialize();
      if (loggedIn) {
        await garage.open(
          client.phone.isEmpty
              ? '${client.session['account']?['userId']}'
              : client.phone,
        );
        final snapshot = garage.data['snapshot'];
        if (snapshot is Map &&
            snapshot['car'] is Map &&
            snapshot['status'] is Map) {
          selected = Map<String, dynamic>.from(snapshot['car']);
          status = Map<String, dynamic>.from(snapshot['status']);
          cached = true;
          cars = [selected!];
        }
      }
      if (loggedIn) {
        starting = false;
        notifyListeners();
        await reload(renew: true);
      }
    } catch (e) {
      error = '$e';
    } finally {
      starting = false;
      notifyListeners();
    }
  }

  Future<void> login(String phone, String code) async {
    _epoch++;
    await client.login(phone, code);
    authGeneration++;
    await garage.open(phone);
    notifyListeners();
    await reload();
    if (loggedIn) {
      authNotice = '登录成功';
      loginNoticePending = false;
      notifyListeners();
    }
  }

  Future<void> reload({bool renew = false}) async {
    if (busy || !loggedIn) {
      return;
    }
    final epoch = _epoch;
    busy = true;
    error = null;
    notifyListeners();
    try {
      if (renew) {
        await client.refresh();
      }
      if (!_valid(epoch)) return;
      final result = await client.vehicles();
      if (!_valid(epoch)) return;
      cars = result;
      final oldVin = selected?['vin'];
      selected =
          cars.where((e) => e['vin'] == oldVin).firstOrNull ??
          cars.where((e) => e['defaultCarFlag'] == true).firstOrNull ??
          cars.firstOrNull;
      if (selected?['vin'] != oldVin || selected == null) {
        status = {};
      }
      if (selected != null) {
        final report = await client.status(selected!);
        if (!_valid(epoch)) return;
        status = report;
        cached = false;
        fetchedAt = DateTime.now();
        await garage.cacheVehicle(selected!, status);
        if (!_valid(epoch)) return;
        loadAddress();
        loadRecentTrips();
        loadColor();
        if (profile.isEmpty) loadProfile();
        if (capability.isEmpty || oldVin != vin) {
          capability = {};
          loadCapabilities();
        }
      }
    } catch (e) {
      if (_valid(epoch)) handleError(e);
      if (_valid(epoch)) error = '$e';
    } finally {
      if (epoch == _epoch) busy = false;
      notifyListeners();
    }
  }

  Future<void> selectCar(Json car) async {
    if (busy || !loggedIn) return;
    final epoch = _epoch;
    selected = car;
    capability = {};
    address = "正在获取地址";
    status = {};
    busy = true;
    error = null;
    notifyListeners();
    try {
      final report = await client.status(car);
      if (!_valid(epoch) || vin != car['vin']) return;
      status = report;
      cached = false;
      fetchedAt = DateTime.now();
      await garage.cacheVehicle(car, status);
      if (!_valid(epoch)) return;
      loadAddress();
      loadRecentTrips();
      loadColor();
      loadCapabilities();
    } catch (e) {
      if (_valid(epoch)) handleError(e);
      if (_valid(epoch)) error = '$e';
    } finally {
      if (epoch == _epoch) busy = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    _epoch++;
    authGeneration++;
    _clearVehicle();
    final clear = garage.clear();
    garage.close();
    final remove = client.logout();
    authNotice = '退出登录成功';
    notifyListeners();
    try {
      await Future.wait([clear, remove]);
    } catch (_) {}
  }

  String value(String group, String field) {
    final raw = status[group]?[field];
    if (raw == null || '$raw'.isEmpty) {
      return '—';
    }
    final number = double.tryParse('$raw');
    if (number == null || !number.isFinite) {
      return '—';
    }
    if (field == 'fuelLevelPct' && (number < 0 || number > 100)) {
      return '—';
    }
    if (field == 'engineCoolantTemperature') {
      return number < -50 || number > 150
          ? '—'
          : number.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
    }
    if (field == 'aveFuelConsumption') {
      return number < 0 || number > 50 ? '—' : number.toStringAsFixed(1);
    }
    if (field == 'voltage') {
      return number >= 0 && number < 100 ? number.toStringAsFixed(1) : '—';
    }
    if (field.startsWith('tyreTemp')) {
      return number >= 0 && number < 150 ? number.toStringAsFixed(0) : '—';
    }
    if (field == 'interiorTemp') {
      if (number < -50 || number > 100) {
        return '—';
      }
      return number.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
    }
    if (number < 0) {
      return '—';
    }
    final whole = number.round().toString();
    if (field == 'odometer') {
      return whole.replaceAllMapped(
        RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
        (m) => '${m[1]},',
      );
    }
    return whole;
  }

  bool? get locked {
    final safety = status['drivingSafetyStatus'];
    if (safety is! Map) {
      return null;
    }
    final signals = [
      'doorLockStatusDriver',
      'doorLockStatusDriverRear',
      'doorLockStatusPassenger',
      'doorLockStatusPassengerRear',
    ].map((key) => safety[key]?.toString()).toList();
    // Official DrivingSafetyStatus.isDoorAllLockNormal uses 1 for locked.
    // Preserve missing/unsupported values as unknown rather than assuming locked.
    if (signals.every((v) => v == '1')) {
      return true;
    }
    if (signals.any((v) => v == '0')) {
      return false;
    }
    return null;
  }

  String get updateTime {
    final raw = status['updateTime']?.toString();
    if (raw == null) {
      return '等待同步';
    }
    final numeric = int.tryParse(raw);
    final time = numeric == null
        ? DateTime.tryParse(raw)
        : DateTime.fromMillisecondsSinceEpoch(
            numeric < 100000000000 ? numeric * 1000 : numeric,
          );
    if (time == null) {
      return '已获取上报';
    }
    final local = time.toLocal();
    return '${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}
