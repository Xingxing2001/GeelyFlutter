import '../api/geely_client.dart';
import 'fuel_ledger.dart';

/// Fuel actually burned over roughly the last 500 km.
///
/// The car's own average is a lifetime display figure. Sources here, best first:
/// litres pumped between full tanks, then per-trip figures weighted by distance.
class RealFuel {
  static const window = 500.0;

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
    required List<Json> trips,
    double? odometer,
    List<double> unlogged = const [],
  }) => pumped(fuelLogs, odometer, unlogged) ?? driven(trips);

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
}
