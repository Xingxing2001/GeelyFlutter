import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingyue_app/services/app_log.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'diagnostics retain request categories, exclude credentials and cap history',
    () async {
      final log = AppLog();
      log.request(
        Uri.parse(
          'https://geely-user-api.geely.com/login?phone=13812345678&token=TOPSECRET',
        ),
        'POST',
        200,
        120,
        'ok',
      );
      final text = await log.export('test');
      expect(text, contains('账号登录'));
      for (final secret in [
        '13812345678',
        'TOPSECRET',
        'geely-user-api',
        '/login?',
      ]) {
        expect(text, isNot(contains(secret)));
      }
      for (var i = 0; i < 500; i++) {
        log.request(
          Uri.parse('https://example.com/raw-private-vin'),
          'GET',
          500,
          i,
          'http_error',
        );
      }
      final data = jsonDecode(await log.export('test'));
      expect((data['events'] as List).length, 400);
      expect(data['events'].last['elapsedMs'], 499);
      await log.clear();
      expect(log.events, isEmpty);
    },
  );
}
