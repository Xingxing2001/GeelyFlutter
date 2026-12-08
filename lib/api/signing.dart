import 'dart:convert';
import 'package:crypto/crypto.dart';

const signedVehicleHeaders = {
  'x-app-id',
  'x-api-signature-nonce',
  'x-timestamp',
  'x-api-signature-version',
  'x-project-id',
  'authorization',
  'accept-language',
  'x-device-id',
  'x-platform',
  'x-app-version',
  'x-ota-version',
  'x-device-brand',
  'x-device-model',
  'x-device-os-version',
  'x-vehicle-identifier',
  'x-vehicle-brand',
  'x-vehicle-series',
  'x-vehicle-model',
  'x-tsp-platform',
  'x-tenant-id',
  'x-sales-platform',
};
String digestBody(String body) =>
    base64Encode(md5.convert(utf8.encode(body)).bytes);
String sign(String secret, String canonical) => base64Encode(
  Hmac(sha256, utf8.encode(secret)).convert(utf8.encode(canonical)).bytes,
);
String accountCanonical(String method, Uri uri, Map<String, String> h) {
  final keys = h['x-ca-signature-headers']!.split(',')..sort();
  final text = StringBuffer(
    '$method\n${h['accept']}\n${h['content-md5'] ?? ''}\n${h['content-type']}\n${h['date']}\n',
  );
  for (final key in keys) {
    text.writeln('$key:${h[key]}');
  }
  text.write(uri.path);
  final query = uri.queryParameters;
  if (query.isNotEmpty) {
    text.write('?');
    final names = query.keys.toList()..sort();
    text.write(
      names.map((k) => query[k]!.isEmpty ? k : '$k=${query[k]}').join('&'),
    );
  }
  return text.toString();
}

String vehicleCanonical(
  String method,
  Uri uri,
  Map<String, String> h,
  String? body,
) {
  final keys = h.keys.where(signedVehicleHeaders.contains).toList()..sort();
  final text = StringBuffer();
  for (final key in keys) {
    text.writeln('$key:${h[key]}');
  }
  if (uri.hasQuery) {
    final pairs = <String, String>{};
    for (final pair in uri.query.split('&')) {
      final i = pair.indexOf('=');
      pairs[i < 0 ? pair : pair.substring(0, i)] = i < 0
          ? ''
          : pair.substring(i + 1);
    }
    final names = pairs.keys.toList()..sort();
    text.writeln(
      names
          .map(
            (k) =>
                '$k=${pairs[k]!.replaceAll('*', '%2A').replaceAll('%2F', '/').replaceAll('%3F', '?')}',
          )
          .join('&'),
    );
  }
  if (body != null) {
    text.writeln(digestBody(body));
  }
  text.write('$method\n${uri.path}');
  return text.toString();
}
