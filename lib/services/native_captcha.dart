import 'dart:async';
import 'package:flutter/services.dart';
import '../api/geely_client.dart';

class NativeCaptcha {
  static const channel = MethodChannel('xingyue/native_captcha');
  static Future<String?> version() => channel.invokeMethod<String>('version');
  static Future<Json?> verify(Json config, {void Function()? onShown}) async {
    channel.setMethodCallHandler((call) async {
      if (call.method == 'shown') {
        onShown?.call();
      }
    });
    try {
      final data = await channel
          .invokeMapMethod<String, dynamic>('verify', {
            'captchaId': config['captchaId'],
            'apiServer': config['apiServer'],
            'resourcePath': config['resourcePath'],
          })
          .timeout(const Duration(seconds: 125));
      if (data == null) {
        return null;
      }
      if ([
        'pass_token',
        'lot_number',
        'gen_time',
        'captcha_output',
      ].any((key) => data[key] is! String || (data[key] as String).isEmpty)) {
        throw const GeelyException('验证返回数据不完整，请重试');
      }
      return data;
    } on PlatformException catch (e) {
      if (e.code == 'cancelled') {
        return null;
      }
      throw GeelyException(e.message ?? '验证加载失败，请重试');
    } on TimeoutException {
      await channel.invokeMethod<void>('cancel');
      throw const GeelyException('验证超时，请重试');
    } finally {
      channel.setMethodCallHandler(null);
    }
  }

  static Future<void> cancel() => channel.invokeMethod<void>('cancel');
}
