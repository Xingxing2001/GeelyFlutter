import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:xingyue_app/api/geely_client.dart';
import 'package:xingyue_app/api/vehicle_identifier.dart';

void main() {
  test(
    'vehicle identifier matches an independently computed AES-CBC vector',
    () {
      expect(
        encryptVehicleIdentifier(
          'TEST-VIN',
          '0123456789abcdef',
          'abcdef0123456789',
        ),
        'BS0e7AVn/7Akr16MazLPGA==',
      );
    },
  );
  test(
    'vehicle status encodes vehicle identifiers as required by official gateway',
    () async {
      final client = GeelyClient(
        transport: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.host, 'gric-hf-api.geely.com');
          expect(request.url.queryParameters, {'latest': '', 'target': 'new'});
          expect(
            request.headers['x-vehicle-identifier'],
            encryptVehicleIdentifier(
              'TEST-VIN',
              '0123456789abcdef',
              'abcdef0123456789',
            ),
          );
          expect(
            request.headers['x-vehicle-series'],
            base64Encode(utf8.encode('KX11-A3-ICE')),
          );
          expect(request.headers['x-vehicle-brand'], 'GEELY');
          expect(request.headers['x-tsp-platform'], '2');
          expect(request.headers.containsKey('x-vehicle-model'), false);
          return http.Response(
            '{"code":"0","data":{"basic":{"distanceToEmpty":"500"}}}',
            200,
          );
        }),
      );
      client.config = {
        'vehicleHeaders': <String, String>{},
        'vehicleSecret': 'test-only-key',
        'vehicleEncryptKey': '0123456789abcdef',
        'vehicleEncryptIv': 'abcdef0123456789',
      };
      client.deviceId = 'test-device';
      client.session = {
        'vehicle': {'accessToken': 'test-token'},
      };
      final status = await client.status({
        'vin': 'TEST-VIN',
        'seriesCode': 'KX11-A3-ICE',
        'brandCode': 'GEELY',
        'tenantId': 'GEELY',
        'tspPlatform': 2,
        'tspHost': 'https://gric-hf-api.geely.com',
      });
      expect(status['basic']['distanceToEmpty'], '500');
      client.dispose();
    },
  );
}
