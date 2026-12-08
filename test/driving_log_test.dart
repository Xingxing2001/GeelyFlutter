import 'package:flutter_test/flutter_test.dart';
import 'package:xingyue_app/models/driving_log.dart';

void main() {
  test(
    'official log fields preserve per-trip values and derive speed only with distance and duration',
    () {
      final row = normalizeDrivingLog({
        'tripId': 't',
        'startTime': 1796576160000,
        'endTime': 1796583343000,
        'distance': 64.0,
        'fuelConsumption': 7.5,
        'startAddress': '起点',
        'endAddress': '终点',
      });
      expect(row['fuelConsumption'], 7.5);
      expect(row['duration'], 7183);
      expect(row['avgSpeed'], closeTo(32.0757, .001));
      expect(row['startName'], '起点');
      final missing = normalizeDrivingLog({'tripId': 'x'});
      expect(missing['distance'], null);
      expect(missing['duration'], null);
      expect(missing['fuelConsumption'], null);
      expect(logDuration(null), '—');
    },
  );
  test('invalid coordinates and unavailable speed are not invented', () {
    final points = normalizeLogPoints([
      {'lat': 22.5, 'lon': 114.1, 'speed': 21},
      {'lat': 999, 'lon': 1},
      {'lat': 0, 'lon': 0},
      {'lat': 22.51, 'lon': 114.11},
    ]);
    expect(points.length, 2);
    expect(points[0]['lat'], 22.5);
    expect(points[1]['speed'], null);
    expect(logDuration(7183), '1小时59分43秒');
  });
  test(
    'verified official trip schema maps kilometers, elapsed time and per-trip fuel',
    () {
      final row = normalizeDrivingLog({
        'tripId': 'TEST',
        'traveledDistance': 64.0,
        'avgSpeed': 31.0,
        'calAvgSpeed': 32.07564059745892,
        'fuelConsumption': 7.5,
        'startTime': 1796556989849,
        'endTime': 1796564172870,
        'trackPoints': [
          {
            'latitude': 22.5,
            'longitude': 114.0,
            'marsCoordinates': false,
            'systemTime': 1796556999000,
            'speed': 23,
          },
        ],
      });
      expect(row['distance'], 64);
      expect(row['duration'], 7183);
      expect(row['avgSpeed'], closeTo(32.0756, .0001));
      expect(row['fuelConsumption'], 7.5);
      final points = row['points'] as List;
      expect(points.single['time'], 1796556999000);
      expect(points.single['lat'], isNot(22.5));
    },
  );
  test(
    'official journal angle milliseconds decode before GPS to GCJ conversion',
    () {
      final normalized = normalizeLogPoints([
        {
          'latitude': 22.5 * 3600000,
          'longitude': 114.0 * 3600000,
          'marsCoordinates': false,
          'systemTime': 1796556999000,
          'speed': 95,
        },
      ]);
      final degrees = normalizeLogPoints([
        {'latitude': 22.5, 'longitude': 114.0, 'marsCoordinates': false},
      ]);
      expect(normalized.length, 1);
      expect(normalized.single['lat'], degrees.single['lat']);
      expect(normalized.single['lon'], degrees.single['lon']);
      expect(normalized.single['speed'], 95);
      expect(
        normalizeLogPoints([
          {'lat': 999, 'lon': 999},
        ]),
        isEmpty,
      );
    },
  );
}
