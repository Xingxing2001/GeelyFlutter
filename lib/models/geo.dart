import 'dart:math' as m;
import '../api/geely_client.dart';

class GeoPoint {
  final double lat, lon;
  const GeoPoint(this.lat, this.lon);
  static GeoPoint? vehicle(Json status) {
    final p = status['basic']?['position'];
    final a = double.tryParse('${p?['latitude']}'),
        b = double.tryParse('${p?['longitude']}');
    if (a == null ||
        b == null ||
        !a.isFinite ||
        !b.isFinite ||
        a.abs() > 90 ||
        b.abs() > 180 ||
        (a == 0 && b == 0)) {
      return null;
    }
    final alreadyGcj = [
      'true',
      '1',
    ].contains('${p?['marsCoordinates']}'.toLowerCase());
    return alreadyGcj ? GeoPoint(a, b) : fromGps(a, b);
  }

  static GeoPoint fromGps(double lat, double lon) {
    if (lon < 72.004 || lon > 137.8347 || lat < .8293 || lat > 55.8271) {
      return GeoPoint(lat, lon);
    }
    const a = 6378245.0, ee = .006693421622965943;
    final x = lon - 105, y = lat - 35;
    var dlat =
        -100 + 2 * x + 3 * y + .2 * y * y + .1 * x * y + .2 * m.sqrt(x.abs());
    dlat += (20 * m.sin(6 * x * m.pi) + 20 * m.sin(2 * x * m.pi)) * 2 / 3;
    dlat += (20 * m.sin(y * m.pi) + 40 * m.sin(y / 3 * m.pi)) * 2 / 3;
    dlat += (160 * m.sin(y / 12 * m.pi) + 320 * m.sin(y * m.pi / 30)) * 2 / 3;
    var dlon = 300 + x + 2 * y + .1 * x * x + .1 * x * y + .1 * m.sqrt(x.abs());
    dlon += (20 * m.sin(6 * x * m.pi) + 20 * m.sin(2 * x * m.pi)) * 2 / 3;
    dlon += (20 * m.sin(x * m.pi) + 40 * m.sin(x / 3 * m.pi)) * 2 / 3;
    dlon += (150 * m.sin(x / 12 * m.pi) + 300 * m.sin(x / 30 * m.pi)) * 2 / 3;
    final rad = lat / 180 * m.pi,
        magic = 1 - ee * m.sin(rad) * m.sin(rad),
        root = m.sqrt(magic);
    dlat = dlat * 180 / ((a * (1 - ee)) / (magic * root) * m.pi);
    dlon = dlon * 180 / (a / root * m.cos(rad) * m.pi);
    return GeoPoint(lat + dlat, lon + dlon);
  }

  Json json() => {'lat': lat, 'lon': lon};
}
