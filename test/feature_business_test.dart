import 'dart:convert';
import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:xingyue_app/models/geo.dart';
import 'package:xingyue_app/models/garage_store.dart';
import 'package:xingyue_app/models/trip_recorder.dart';
import 'package:xingyue_app/models/control_command.dart';
import 'package:xingyue_app/api/geely_client.dart';
import 'package:xingyue_app/services/amap_service.dart';

Json sample(DateTime time, double lat, double lon, double speed, double odo) =>
    {
      'updateTime': time.millisecondsSinceEpoch.toString(),
      'basic': {
        'speed': '$speed',
        'position': {
          'latitude': lat,
          'longitude': lon,
          'marsCoordinates': 'true',
          'posCanBeTrusted': 'true',
        },
      },
      'additionalMaintenanceStatus': {'odometer': '$odo'},
    };
void main() {
  test('request timeout includes waiting for response headers', () async {
    final client = GeelyClient(
      transport: MockClient((r) => Completer<http.Response>().future),
      requestTimeout: const Duration(milliseconds: 5),
    );
    await expectLater(
      client.send('GET', Uri.parse('https://example.test/'), {}, null),
      throwsA(isA<GeelyException>()),
    );
    client.dispose();
  });

  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  test(
    'GPS coordinates convert exactly once to AMap coordinates; invalid positions are rejected',
    () {
      final p = GeoPoint.fromGps(39.908823, 116.397470);
      expect(p.lat, closeTo(39.9102265, .00001));
      expect(p.lon, closeTo(116.4037136, .00001));
      final status = sample(DateTime.now(), p.lat, p.lon, 0, 10);
      expect(GeoPoint.vehicle(status)!.lon, p.lon);
      expect(
        GeoPoint.vehicle({
          'basic': {
            'position': {'latitude': 0, 'longitude': 0},
          },
        }),
        isNull,
      );
      expect(GeoPoint.fromGps(51, -.1).lon, -.1);
    },
  );
  test(
    'local records isolate both accounts and vehicles and survive restore',
    () async {
      final s = GarageStore(const FlutterSecureStorage());
      await s.open('account-A');
      await s.upsert('fuelLogs', 'car-A', {'amount': 100});
      expect(s.records('fuelLogs', 'car-B'), isEmpty);
      await s.open('account-B');
      expect(s.records('fuelLogs', 'car-A'), isEmpty);
      await s.open('account-A');
      expect(s.records('fuelLogs', 'car-A').single['amount'], 100);
      await s.clear();
      await s.open('account-A');
      expect(s.records('fuelLogs', 'car-A'), isEmpty);
    },
  );
  test(
    'fence baseline and repeated reports create no events; crossing creates exactly one',
    () async {
      final s = GarageStore(const FlutterSecureStorage());
      await s.upsert('fences', 'car', {
        'id': 'f',
        'name': 'test',
        'lat': 30.0,
        'lon': 120.0,
        'radius': 500,
        'enabled': true,
        'enter': true,
        'exit': true,
      });
      final t = DateTime.now();
      await s.evaluateFences('car', sample(t, 30, 120, 0, 1));
      expect(s.records('fenceEvents', 'car'), isEmpty);
      final outside = sample(
        t.add(const Duration(minutes: 1)),
        30.02,
        120,
        0,
        1,
      );
      await s.evaluateFences('car', outside);
      await s.evaluateFences('car', outside);
      expect(s.records('fenceEvents', 'car').length, 1);
      expect(s.records('fenceEvents', 'car').single['event'], '离开');
    },
  );
  test(
    'trip recording ignores stale and duplicate reports and closes only from new stopped reports',
    () async {
      final s = GarageStore(const FlutterSecureStorage());
      await s.setPreference('recordTrips', true);
      final t = DateTime.now().subtract(const Duration(minutes: 3));
      await TripRecorder.sample(s, 'car', sample(t, 30, 120, 25, 100));
      await TripRecorder.sample(s, 'car', sample(t, 30, 120, 25, 100));
      await TripRecorder.sample(
        s,
        'car',
        sample(t.add(const Duration(minutes: 1)), 30.01, 120, 0, 103),
      );
      expect(s.records('trips', 'car'), isEmpty);
      await TripRecorder.sample(
        s,
        'car',
        sample(t.add(const Duration(minutes: 2)), 30.01, 120, 0, 103),
      );
      final trip = s.records('trips', 'car').single;
      expect(trip['distance'], 3);
      expect((trip['points'] as List).length, 3);
      await TripRecorder.sample(
        s,
        'car',
        sample(t.subtract(const Duration(days: 1)), 30, 120, 25, 99),
      );
      expect(s.records('trips', 'car').length, 1);
    },
  );
  test(
    'AMap errors are surfaced and successful addresses are cached',
    () async {
      var count = 0;
      final service = AmapService(
        transport: MockClient((r) async {
          count++;
          return http.Response(
            jsonEncode({
              'status': '1',
              'regeocode': {'formatted_address': 'test address'},
            }),
            200,
          );
        }),
      );
      service.config = {'serviceKey': 'test-only'};
      expect(await service.address(30, 120), 'test address');
      expect(await service.address(30, 120), 'test address');
      expect(count, 1);
      final broken = AmapService(
        transport: MockClient(
          (r) async => http.Response('{"status":"0","infocode":"10001"}', 200),
        ),
      )..config = {'serviceKey': 'test-only'};
      await expectLater(broken.search('test'), throwsA(isA<GeelyException>()));
    },
  );
  test(
    'remote commands use official parameter types and never include fake status',
    () {
      final ac = ControlCommand.climate(true, 24.5, 15).body;
      expect(ac['serviceId'], 'ZAF');
      expect(ac.containsKey('fakeStatus'), false);
      final params = ac['setting']['serviceParameters'] as List;
      expect(params.first, {'key': 'AC', 'value': true});
      expect(params[1], {'key': 'AC.temp', 'value': '24.5'});
      expect(ControlCommand.lock(false).body['serviceId'], 'RDU');
      expect(ControlCommand.window('window', false).body['command'], 'stop');
    },
  );
}
