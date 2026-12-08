import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingyue_app/services/native_captcha.dart';
import 'package:xingyue_app/api/geely_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'dart:convert';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('xingyue/native_captcha');
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );
  test(
    'native proof is checked for completeness and cancellation is not a failure',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => {
          'pass_token': 'p',
          'lot_number': 'l',
          'gen_time': 'g',
          'captcha_output': 'c',
        },
      );
      final proof = await NativeCaptcha.verify({
        'captchaId': 'test',
        'apiServer': 'https://captcha4.geely.com',
        'resourcePath': 'https://captcha4.geely.com/www/gt4-index.html',
      });
      expect(proof!['lot_number'], 'l');
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => {'pass_token': 'p'},
      );
      await expectLater(
        NativeCaptcha.verify({}),
        throwsA(isA<GeelyException>()),
      );
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => throw PlatformException(code: 'cancelled'),
      );
      expect(await NativeCaptcha.verify({}), isNull);
    },
  );
  test(
    'proof validation calls only official verification endpoint and never requests SMS',
    () async {
      final calls = <String>[];
      final client =
          GeelyClient(
              transport: MockClient((r) async {
                calls.add(r.url.path);
                expect(r.url.host, 'geely-user-api.geely.com');
                expect(jsonDecode(r.body), {
                  'passToken': 'p',
                  'lotNumber': 'l',
                  'genTime': 'g',
                  'captchaOutput': 'c',
                });
                return http.Response(
                  '{"code":"success","data":{"pass":true,"certifyId":"test-only"}}',
                  200,
                );
              }),
            )
            ..config = {
              'accountSecret': 'test',
              'accountHeaders': {'x-ca-signature-headers': 'x-ca-nonce'},
            }
            ..deviceId = 'test-device';
      final id = await client.validateCaptcha({
        'pass_token': 'p',
        'lot_number': 'l',
        'gen_time': 'g',
        'captcha_output': 'c',
      });
      expect(id, 'test-only');
      expect(calls, ['/api/v1/security/geeTestV4/validate']);
      client.dispose();
    },
  );
}
