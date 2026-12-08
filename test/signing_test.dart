import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingyue_app/api/signing.dart';

void main() {
  test(
    'vehicle signature sorts only selected headers and encoded query, includes body digest',
    () {
      final uri = Uri.parse(
        'https://example.test/vehicle/status?z=a%2Fb&a=x%3Fy',
      );
      final h = {
        'authorization': 'Bearer token',
        'x-timestamp': '123',
        'accept': 'ignored',
        'x-app-id': 'app',
      };
      final actual = vehicleCanonical('POST', uri, h, '{"a":1}');
      expect(
        actual,
        'authorization:Bearer token\nx-app-id:app\nx-timestamp:123\na=x?y&z=a/b\n${digestBody('{"a":1}')}\nPOST\n/vehicle/status',
      );
    },
  );
  test(
    'account signature preserves unencoded sorted query and selected header order',
    () {
      final h = {
        'accept': 'application/json',
        'content-type': 'application/json',
        'date': 'date',
        'x-ca-signature-headers': 'x-ca-timestamp,x-ca-key',
        'x-ca-timestamp': '123',
        'x-ca-key': 'key',
      };
      expect(
        accountCanonical(
          'GET',
          Uri.parse('https://example.test/auth?z=x%2By&a=1'),
          h,
        ),
        'GET\napplication/json\n\napplication/json\ndate\nx-ca-key:key\nx-ca-timestamp:123\n/auth?a=1&z=x+y',
      );
    },
  );
  test('HMAC matches published SHA256 test vector', () {
    expect(
      base64Decode(
        sign('key', 'The quick brown fox jumps over the lazy dog'),
      ).map((b) => b.toRadixString(16).padLeft(2, '0')).join(),
      'f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8',
    );
  });
}
