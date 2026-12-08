import '../api/geely_client.dart';
import 'garage_store.dart';
import 'geo.dart';

class TripRecorder {
  static Future<void> sample(GarageStore store, String vin, Json status) async {
    if (!store.preference('recordTrips')) {
      return;
    }
    final point = GeoPoint.vehicle(status),
        speed = double.tryParse('${status['basic']?['speed']}');
    final raw = '${status['updateTime'] ?? ''}', numTime = int.tryParse(raw);
    final time = numTime == null
        ? DateTime.tryParse(raw)
        : DateTime.fromMillisecondsSinceEpoch(
            numTime < 100000000000 ? numTime * 1000 : numTime,
          );
    if (point == null ||
        speed == null ||
        speed < 0 ||
        time == null ||
        DateTime.now().difference(time).abs() > const Duration(minutes: 10)) {
      return;
    }
    store.data['tripSamples'] ??= <String, dynamic>{};
    final previous = store.data['tripSamples'][vin];
    if (previous is Map &&
        (previous['time'] == raw ||
            (previous['epoch'] is num &&
                (previous['epoch'] as num) >= time.millisecondsSinceEpoch))) {
      return;
    }
    store.data['tripSamples'][vin] = {
      'time': raw,
      'epoch': time.millisecondsSinceEpoch,
    };
    store.data['activeTrips'] ??= <String, dynamic>{};
    final current = store.data['activeTrips'][vin];
    if (current == null && speed <= 0) {
      return;
    }
    final trip = current is Map
        ? Map<String, dynamic>.from(current)
        : <String, dynamic>{
            'id': time.microsecondsSinceEpoch.toString(),
            'vin': vin,
            'start': time.toIso8601String(),
            'startOdometer': status['additionalMaintenanceStatus']?['odometer'],
            'points': <dynamic>[],
            'source': '本机记录',
            'stopCount': 0,
          };
    final points = List<dynamic>.from(trip['points'] ?? []);
    points.add({
      ...point.json(),
      'time': time.toIso8601String(),
      'speed': speed,
    });
    trip['points'] = points.take(3000).toList();
    trip['end'] = time.toIso8601String();
    trip['startName'] = '车辆上报起点';
    trip['endName'] = '车辆上报终点';
    final startOdo = double.tryParse('${trip['startOdometer']}'),
        endOdo = double.tryParse(
          '${status['additionalMaintenanceStatus']?['odometer']}',
        );
    trip['distance'] = startOdo != null && endOdo != null && endOdo >= startOdo
        ? endOdo - startOdo
        : null;
    trip['duration'] = time.difference(DateTime.parse(trip['start'])).inSeconds;
    trip['stopCount'] = speed <= 0 ? (trip['stopCount'] as int) + 1 : 0;
    if ((trip['stopCount'] as int) >= 2) {
      trip['complete'] = true;
      store.data['activeTrips'].remove(vin);
      await store.upsert('trips', vin, trip);
    } else {
      store.data['activeTrips'][vin] = trip;
    }
  }
}
