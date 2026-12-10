import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:xingyue_app/services/amap_service.dart';
import 'package:xingyue_app/api/geely_client.dart';

void main() {
  test(
    'weather resolves vehicle coordinates into adcode and caches recent report',
    () async {
      final calls = <Uri>[];
      final service = AmapService(
        transport: MockClient((r) async {
          calls.add(r.url);
          if (r.url.path.contains('regeo')) {
            expect(r.url.queryParameters['location'], '113.9,22.6');
            return http.Response(
              jsonEncode({
                'status': '1',
                'regeocode': {
                  'addressComponent': {'adcode': '440307'},
                },
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          expect(r.url.path, '/v3/weather/weatherInfo');
          expect(r.url.queryParameters['city'], '440307');
          expect(r.url.queryParameters['extensions'], 'base');
          return http.Response(
            jsonEncode({
              'status': '1',
              'lives': [
                {
                  'city': '龙岗区',
                  'temperature': '23',
                  'weather': '晴',
                  'reporttime': '2026-12-10 23:00:00',
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      )..config = {'serviceKey': 'test'};
      expect((await service.weatherAt(22.6, 113.9))['temperature'], '23');
      await service.weatherAt(22.6, 113.9);
      expect(calls.length, 2);
      await service.weatherAt(22.6, 113.9, refresh: true);
      expect(calls.length, 4);
    },
  );
  test('missing city or API errors never produce invented weather', () async {
    final service = AmapService(
      transport: MockClient(
        (_) async => http.Response('{"status":"1","regeocode":{}}', 200),
      ),
    )..config = {'serviceKey': 'test'};
    await expectLater(
      service.weatherAt(22.6, 113.9),
      throwsA(isA<GeelyException>()),
    );
  });
  test('static map uses vehicle center and rejects JSON API errors', () async {
    final service = AmapService(
      transport: MockClient((r) async {
        expect(r.url.queryParameters['location'], '113.90000,22.60000');
        return http.Response('{"status":"0","infocode":"10009"}', 200);
      }),
    )..config = {'serviceKey': 'test'};
    await expectLater(
      service.mapPreview(22.6, 113.9),
      throwsA(isA<GeelyException>()),
    );
  });
}
