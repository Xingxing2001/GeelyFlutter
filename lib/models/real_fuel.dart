import '../api/geely_client.dart';
import 'fuel_ledger.dart';

/// Fuel actually burned over roughly the last 500 km.
///
/// The car's own average is a lifetime display figure. Sources here, best first:
/// litres pumped between full tanks, the fall of the tank gauge against the
/// odometer, and finally the car's per-trip figures weighted by distance.
class RealFuel {
  static const window = 500.0;

  /// 星越 L petrol models.
  static const tankLitres = 55.0;

  final double lPer100, km;
  final String source;
  const RealFuel(this.lPer100, this.km, this.source);

  String get text => lPer100.toStringAsFixed(1);

  static RealFuel? _of(double litres, double km, String source) {
    if (km <= 0) return null;
    final v = litres / km * 100;
    return v.isFinite && v > 1 && v < 40 ? RealFuel(v, km, source) : null;
  }

  static RealFuel? of({
    required List<Json> fuelLogs,
    required List<dynamic> samples,
    required List<Json> trips,
    double? odometer,
    List<double> unlogged = const [],
  }) => pumped(fuelLogs, odometer, unlogged) ?? gauge(samples) ?? driven(trips);

  /// Full tank to full tank, while the last fill is recent enough to matter.
  /// [unlogged] odometers of detected refuels the owner has not entered.
  static RealFuel? pumped(
    List<Json> logs,
    double? odometer, [
    List<double> unlogged = const [],
  ]) {
    double? last;
    for (final r in logs) {
      final odo = fuelNumber(r['odometer']);
      if (r['fullTank'] == true &&
          odo != null &&
          (last == null || odo > last)) {
        last = odo;
      }
    }
    if (last == null ||
        odometer == null ||
        odometer < last ||
        odometer - last > window) {
      return null;
    }
    var km = 0.0, litres = 0.0, end = last;
    for (final i in FuelLedger.intervals(logs).reversed) {
      // A tank does not last this long: a fill was never logged.
      if ((i['distance'] as double) > 900 || (i['lPer100'] as double) < 4) {
        break;
      }
      final start = end - (i['distance'] as double);
      if (unlogged.any((o) => o > start && o < end)) break;
      end = start;
      km += i['distance'] as double;
      litres += i['liters'] as double;
      if (km >= window) break;
    }
    return km < 200 ? null : _of(litres, km, '加油实测');
  }

  /// Oldest first: {odo, pct}.
  static RealFuel? gauge(List<dynamic> samples) {
    final latest = samples.isEmpty ? null : samples.last;
    final newestOdometer = latest is Map ? fuelNumber(latest['odo']) : null;
    if (newestOdometer == null) return null;
    final cutoff = newestOdometer - window;
    var km = 0.0, pct = 0.0;
    for (var i = samples.length - 1; i > 0 && km < window; i--) {
      final a = samples[i - 1], b = samples[i];
      if (a is! Map || b is! Map) continue;
      final o1 = fuelNumber(a['odo']), o2 = fuelNumber(b['odo']);
      final p1 = fuelNumber(a['pct']), p2 = fuelNumber(b['pct']);
      if (o1 == null || o2 == null || p1 == null || p2 == null || o2 < o1) {
        continue;
      }
      // Refuelled in between: the fuel used on that stretch is unknowable.
      if (p2 - p1 > 3) continue;
      final d = o2 - o1, rate = (p1 - p2) / 100 * tankLitres / (d + .01) * 100;
      // Long gaps may hide a refuel, as may an impossibly low thirst.
      if (d > 120 || (d >= 40 && (rate < 3 || rate > 30))) continue;
      if (o2 <= cutoff) break;
      final distance = o1 < cutoff ? o2 - cutoff : d;
      km += distance;
      pct += d == 0 ? p1 - p2 : (p1 - p2) * distance / d;
    }
    return km < 200 ? null : _of(pct / 100 * tankLitres, km, '油箱实测');
  }

  /// Newest trips first.
  static RealFuel? driven(List<Json> trips) {
    var km = 0.0, litres = 0.0;
    for (final t in trips) {
      final d = fuelNumber(t['distance']), f = fuelNumber(t['fuelConsumption']);
      if (d == null || d <= 0 || f == null || f <= 0 || f > 60) continue;
      final part = km + d > window ? window - km : d;
      km += part;
      litres += part * f / 100;
      if (km >= window) break;
    }
    return km < 50 ? null : _of(litres, km, '行程统计');
  }

  /// Remember gauge against odometer at each report.
  static void observe(Json data, String vin, Json status) {
    dynamic read(String g, String k) =>
        status[g] is Map ? (status[g] as Map)[k] : null;
    final odo = fuelNumber(read('additionalMaintenanceStatus', 'odometer'));
    final pct = fuelNumber(read('runningStatus', 'fuelLevelPct'));
    if (vin.isEmpty ||
        odo == null ||
        odo <= 0 ||
        odo > 2000000 ||
        pct == null ||
        pct <= 0 ||
        pct > 100) {
      return;
    }
    final all = data['fuelSamples'] is Map
        ? data['fuelSamples'] as Map
        : data['fuelSamples'] = <String, dynamic>{};
    final rows = all[vin] is List ? all[vin] as List : all[vin] = <dynamic>[];
    final last = rows.isEmpty ? null : rows.last;
    final o = last is Map ? fuelNumber(last['odo']) : null;
    final p = last is Map ? fuelNumber(last['pct']) : null;
    if (o != null && odo < o) return;
    // Parked noise is not consumption; a refuel while parked is kept.
    if (o != null && p != null && odo - o < 2 && (pct - p).abs() <= 3) return;
    rows.add({'odo': odo, 'pct': pct});
    rows.removeWhere(
      (r) => r is! Map || odo - (fuelNumber(r['odo']) ?? 0) > window * 2,
    );
    if (rows.length > 400) rows.removeRange(0, rows.length - 400);
  }
}
