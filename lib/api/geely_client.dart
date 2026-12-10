import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'signing.dart';
import '../services/app_log.dart';
import 'vehicle_identifier.dart';

typedef Json = Map<String, dynamic>;

class GeelyException implements Exception {
  final String message;
  final bool expired;
  const GeelyException(this.message, {this.expired = false});
  @override
  String toString() => message;
}

class GeelyClient {
  final FlutterSecureStorage storage;
  final http.Client transport;
  final Duration requestTimeout;
  Json config = {}, session = {};
  String deviceId = '';
  Future<void> _sessionStorage = Future.value();
  Future<void> _storeSession(Future<void> Function() action) {
    final op = _sessionStorage.catchError((_) {}).then((_) => action());
    _sessionStorage = op.catchError((_) {});
    return op;
  }

  VoidCallback? onSessionExpired;
  int sessionEpoch = 0;
  static const _responseEpoch = '__clientSessionEpoch';
  bool isExpired(Json r) =>
      ['401', '40101', '00A01'].contains('${r['code']}') ||
      RegExp(
        r'(登录|登陆).{0,8}(过期|失效)|token.{0,8}(expired|invalid)',
        caseSensitive: false,
      ).hasMatch('${r['msg'] ?? r['message'] ?? ''}');
  void expire([int? requestEpoch]) {
    if (!loggedIn || (requestEpoch != null && requestEpoch != sessionEpoch)) {
      return;
    }
    sessionEpoch++;
    session = {};
    onSessionExpired?.call();
    unawaited(
      _storeSession(() => storage.delete(key: 'session')).catchError((_) {}),
    );
  }

  GeelyClient({
    FlutterSecureStorage? storage,
    http.Client? transport,
    this.requestTimeout = const Duration(seconds: 25),
  }) : storage = storage ?? const FlutterSecureStorage(),
       transport = transport ?? http.Client();
  bool get loggedIn => session['account'] is Map;
  String get phone => session['phone']?.toString() ?? '';
  String nonce() {
    final random = Random.secure();
    final b = List<int>.generate(16, (_) => random.nextInt(256));
    b[6] = (b[6] & 15) | 64;
    b[8] = (b[8] & 63) | 128;
    final s = b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
    return '${s.substring(0, 8)}-${s.substring(8, 12)}-${s.substring(12, 16)}-${s.substring(16, 20)}-${s.substring(20)}';
  }

  Future<void> initialize() async {
    config = jsonDecode(await rootBundle.loadString('assets/connection.json'));
    deviceId = await storage.read(key: 'deviceId') ?? nonce();
    await storage.write(key: 'deviceId', value: deviceId);
    final saved = await storage.read(key: 'session');
    if (saved != null) {
      session = jsonDecode(saved);
    }
  }

  Future<void> save() {
    final data = jsonEncode(session);
    return _storeSession(() => storage.write(key: 'session', value: data));
  }

  Future<void> logout() async {
    sessionEpoch++;
    session = {};
    await _storeSession(() => storage.delete(key: 'session'));
  }

  Json dataObject(Json response) {
    check(response);
    if (response['data'] is! Map) {
      throw const GeelyException('服务返回数据异常，请稍后重试');
    }
    return Map<String, dynamic>.from(response['data']);
  }

  void check(Json r) {
    if (!['0', 'success'].contains('${r['code']}')) {
      final expired = isExpired(r);
      if (expired) expire(r[_responseEpoch] as int?);
      throw GeelyException(
        expired
            ? '登录已过期，请重新登录'
            : '${r['msg'] ?? r['message'] ?? '请求未成功，请稍后重试'}',
        expired: expired,
      );
    }
  }

  Future<Json> send(
    String method,
    Uri uri,
    Map<String, String> headers,
    String? body,
  ) async {
    final requestEpoch = sessionEpoch;
    final elapsed = Stopwatch()..start();
    int? httpStatus;
    var outcome = 'network_error';
    try {
      final request = http.Request(method, uri)
        ..headers.addAll(headers)
        ..followRedirects = false;
      if (body != null) {
        request.bodyBytes = utf8.encode(body);
      }
      final response = await transport
          .send(request)
          .then(http.Response.fromStream)
          .timeout(requestTimeout);
      httpStatus = response.statusCode;
      outcome = 'http_error';
      if (response.statusCode == 401) {
        expire(requestEpoch);
        throw const GeelyException('登录已过期，请重新登录', expired: true);
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        if (kDebugMode) {
          try {
            final problem = jsonDecode(utf8.decode(response.bodyBytes));
            final message =
                '${problem['msg'] ?? problem['message'] ?? problem['error'] ?? ''}'
                    .replaceAll(RegExp(r'[A-Za-z0-9_+/=-]{40,}'), '[redacted]');
            debugPrint(
              'Geely response: ${uri.host}${uri.path} HTTP ${response.statusCode}; code=${problem['code']}; message=$message',
            );
          } catch (_) {
            debugPrint(
              'Geely response: ${uri.host}${uri.path} HTTP ${response.statusCode}; non-JSON response',
            );
          }
        }
        throw GeelyException('服务暂时无法访问（${response.statusCode}），请稍后重试');
      }
      final result = Map<String, dynamic>.from(
        jsonDecode(utf8.decode(response.bodyBytes)),
      );
      result[_responseEpoch] = requestEpoch;
      if (isExpired(result)) expire(requestEpoch);
      if (requestEpoch != sessionEpoch) {
        throw const GeelyException('登录状态已变更，请重试');
      }
      outcome = ['0', 'success'].contains('${result['code']}')
          ? 'ok'
          : 'business_error';
      return result;
    } on GeelyException {
      rethrow;
    } catch (_) {
      throw const GeelyException('网络连接失败，请检查网络后重试');
    } finally {
      AppLog.instance.request(
        uri,
        method,
        httpStatus,
        elapsed.elapsedMilliseconds,
        outcome,
      );
    }
  }

  Future<Json> account(String method, String path, [Json? payload]) async {
    final uri = Uri.parse('https://geely-user-api.geely.com$path');
    final h = Map<String, String>.from(config['accountHeaders']);
    h.addAll({
      'accept': 'application/json; charset=utf-8',
      'content-type': 'application/json; charset=utf-8',
      'date': HttpDate.format(DateTime.now()),
      'x-ca-nonce': nonce(),
      'x-ca-timestamp': '${DateTime.now().millisecondsSinceEpoch}',
      'platform': 'Android',
      'gl_dev_id': deviceId,
      'devicesn': deviceId,
      'gl_dev_model': 'XingyueClient',
      'gl_dev_brand': Platform.isIOS ? 'Apple' : 'Android',
      'gl_dev_platform': 'android',
      'gl_os_version': Platform.operatingSystemVersion,
      'user-agent': 'okhttp/4.11.0',
      'token': '${session['account']?['token'] ?? ''}',
      'txcookie':
          '${session['account']?['txCookie'] ?? session['txCookie'] ?? ''}',
      'gl_user_id': '${session['account']?['userId'] ?? ''}',
    });
    final body = payload == null ? null : jsonEncode(payload);
    if (body != null) {
      h['content-md5'] = digestBody(body);
    }
    h['x-ca-signature'] = sign(
      config['accountSecret'],
      accountCanonical(method, uri, h),
    );
    return send(method, uri, h, body);
  }

  Future<Json> vehicle(
    String method,
    String path, {
    Json? payload,
    Json? car,
    Map<String, String>? extraHeaders,
  }) async {
    var host = 'https://gric-api.geely.com';
    if (car != null) {
      final candidate = Uri.tryParse('${car['tspHost']}');
      if (candidate == null ||
          candidate.scheme != 'https' ||
          !candidate.host.endsWith('.geely.com') ||
          candidate.hasPort ||
          candidate.userInfo.isNotEmpty) {
        throw const GeelyException('车辆服务地址异常');
      }
      host = candidate.origin;
    }
    final uri = Uri.parse('$host$path');
    final h = Map<String, String>.from(config['vehicleHeaders']);
    h.addAll({
      'accept': 'application/json',
      'content-type': 'application/json; charset=utf-8',
      'accept-language': 'zh_CN',
      'x-device-id': deviceId,
      'x-device-brand': Platform.isIOS ? 'Apple' : 'Android',
      'x-device-model': 'XingyueClient',
      'x-device-os-version': Platform.operatingSystemVersion,
      'x-api-signature-nonce': nonce(),
      'x-timestamp': '${DateTime.now().millisecondsSinceEpoch}',
      'user-agent': 'okhttp/4.11.0',
    });
    if (session['vehicle'] != null) {
      h['authorization'] = 'Bearer ${session['vehicle']['accessToken']}';
    }
    if (car != null) {
      h.addAll({
        'x-vehicle-identifier': encryptVehicleIdentifier(
          '${car['vin']}',
          config['vehicleEncryptKey'],
          config['vehicleEncryptIv'],
        ),
        'x-vehicle-brand': '${car['brandCode'] ?? ''}',
        'x-vehicle-series': base64Encode(
          utf8.encode('${car['seriesCode'] ?? ''}'),
        ),
        'x-tsp-platform': '${car['tspPlatform'] ?? ''}',
        'x-tenant-id': '${car['tenantId'] ?? ''}',
      });
    }
    if (extraHeaders != null) {
      h.addAll(extraHeaders);
    }
    final body = payload == null ? null : jsonEncode(payload);
    h['x-signature'] = sign(
      config['vehicleSecret'],
      vehicleCanonical(method, uri, h, body),
    );
    return send(method, uri, h, body);
  }

  Future<Json> captchaConfig() async => dataObject(
    await account(
      'GET',
      '/api/v1/security/config?type=${Uri.encodeQueryComponent(config['captchaType'])}',
    ),
  );
  Future<String> validateCaptcha(Json proof) async {
    final validated = dataObject(
      await account('POST', '/api/v1/security/geeTestV4/validate', {
        'passToken': proof['pass_token'],
        'lotNumber': proof['lot_number'],
        'genTime': proof['gen_time'],
        'captchaOutput': proof['captcha_output'],
      }),
    );
    if (validated['pass'] != true) {
      throw const GeelyException('图形验证未通过，请重新验证');
    }
    final id = validated['certifyId'];
    if (id is! String || id.isEmpty) {
      throw const GeelyException('验证未返回凭据，请重试');
    }
    return id;
  }

  Future<void> sendSms(String phone, Json proof) async {
    final certifyId = await validateCaptcha(proof);
    final result = await account('POST', '/api/v1/message/sendSmsCode', {
      'mobile': phone,
      'certifyId': certifyId,
      'scene': 'login',
    });
    check(result);
    session['txCookie'] = result['data']?['txCookie'] ?? '';
  }

  Future<void> login(String phone, String code) async {
    final accountSession = dataObject(
      await account('POST', '/api/v2/userCenter/login/useCode', {
        'phone': phone,
        'identifyCode': code,
      }),
    );
    session['account'] = accountSession;
    session['phone'] = phone;
    await save();
    await exchange();
  }

  Future<void> exchange() async {
    final code = await account(
      'GET',
      '/auth/accessCode?clientId=${Uri.encodeQueryComponent(config['clientId'])}',
    );
    check(code);
    session['vehicle'] = dataObject(
      await vehicle(
        'POST',
        '/ms-midground-user/api/v1.0/user/auth/get/token',
        payload: {'authCode': code['data'], 'identityType': 1},
      ),
    );
    await save();
  }

  Future<void> refresh() async {
    final epoch = sessionEpoch;
    final old = Map<String, dynamic>.from(session['account']);
    final updated = dataObject(
      await account(
        'GET',
        '/api/v1/user/refresh?refreshToken=${Uri.encodeQueryComponent(old['refreshToken'])}',
      ),
    );
    if (epoch != sessionEpoch || !loggedIn) return;
    session['account'] = {...old, ...updated};
    await save();
    if (session['vehicle'] == null) {
      await exchange();
      return;
    }
    final renewed = await vehicle(
      'POST',
      '/ms-midground-user/api/v1.0/user/auth/refresh/token',
      payload: {'refreshToken': session['vehicle']['refreshToken']},
    );
    if (epoch != sessionEpoch || !loggedIn) return;
    if ('${renewed['code']}' == '0') {
      session['vehicle'] = {...session['vehicle'], ...dataObject(renewed)};
      await save();
    } else {
      await exchange();
    }
  }

  Future<List<Json>> vehicles() async {
    if (session['vehicle'] == null) {
      await exchange();
    }
    final result = await vehicle(
      'GET',
      '/ms-vehicle-core/api/v1.0/vehicle/favorite-vehicles',
    );
    check(result);
    if (result['data'] is! List) {
      throw const GeelyException('车辆列表格式异常');
    }
    return (result['data'] as List)
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<Json> status(Json car) async => dataObject(
    await vehicle(
      'GET',
      '/ms-vehicle-status/api/v2.0/vehicle/status/latest?latest=&target=new',
      car: car,
    ),
  );
  void dispose() => transport.close();
}
