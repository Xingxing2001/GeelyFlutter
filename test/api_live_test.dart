import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingyue_app/api/geely_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'fresh locally signed request fetches official captcha configuration',
    () async {
      final previous = HttpOverrides.current;
      HttpOverrides.global = null;
      final client = GeelyClient();
      try {
        client.config = jsonDecode(
          await rootBundle.loadString('assets/connection.json'),
        );
        client.deviceId = client.nonce();
        final data = await client.captchaConfig();
        expect(data['captchaId'], isA<String>());
        expect((data['captchaId'] as String).isNotEmpty, true);
        expect(data['apiServer'], 'https://captcha4.geely.com');
      } finally {
        client.dispose();
        HttpOverrides.global = previous;
      }
    },
    skip: !const bool.fromEnvironment('LIVE_API'),
  );
}
