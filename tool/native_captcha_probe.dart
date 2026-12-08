import 'dart:convert';
// Read-only verification probe. No SMS send/login call and no product entry point.
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:xingyue_app/api/geely_client.dart';
import 'package:xingyue_app/services/native_captcha.dart';
import 'package:xingyue_app/ui/design.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: Probe()));
}

class Probe extends StatefulWidget {
  const Probe({super.key});
  @override
  State<Probe> createState() => ProbeState();
}

class ProbeState extends State<Probe> {
  final client = GeelyClient();
  bool busy = false;
  String state = '准备验证', detail = '只校验图形验证，不发送短信、不修改登录会话。';
  @override
  void initState() {
    super.initState();
  }

  void update(String s, String d) {
    if (mounted) {
      setState(() {
        state = s;
        detail = d;
      });
    }
    debugPrint('NATIVE_CAPTCHA_PROBE $s');
  }

  Future<void> start() async {
    setState(() => busy = true);
    try {
      client.config = Map<String, dynamic>.from(await _configuration());
      client.deviceId = client.nonce();
      final version = await NativeCaptcha.version();
      update('SDK 已就绪', 'Android SDK $version，正在获取吉利配置。');
      final config = await client.captchaConfig();
      update('配置已获取', '正在加载原生验证弹层。');
      final proof = await NativeCaptcha.verify(
        config,
        onShown: () => update('验证弹层已显示', '请手动完成图形验证。'),
      );
      if (proof == null) {
        update('已取消', '可以再次尝试，不会发送短信。');
        return;
      }
      update('SDK 返回凭据', '正在提交吉利验证接口进行校验。');
      final certifyId = await client.validateCaptcha(proof);
      update('吉利校验通过', '原生 SDK → 图形验证 → 吉利校验完整通过。未发送短信。');
      debugPrint(
        'NATIVE_CAPTCHA_PROBE official_validation_pass=true certify_id_present=${certifyId.isNotEmpty}',
      );
    } catch (e) {
      update('验证未完成', '$e');
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<dynamic> _configuration() async {
    final text = await rootBundle.loadString('assets/connection.json');
    return _decode(text);
  }

  dynamic _decode(String s) => jsonDecode(s);
  @override
  void dispose() {
    client.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    backgroundColor: const Color(0xfff1f4f5),
    appBar: AppBar(title: const Text('原生验证兼容性测试')),
    body: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 36),
          Text(state, style: type(26, weight: FontWeight.w500)),
          const SizedBox(height: 20),
          Text(detail, style: type(15, color: AppColors.body)),
          const SizedBox(height: 30),
          FilledButton(
            onPressed: busy ? null : start,
            child: Text(busy ? '验证中…' : '开始原生图形验证'),
          ),
          const SizedBox(height: 15),
          if (busy)
            TextButton(
              onPressed: NativeCaptcha.cancel,
              child: const Text('取消验证'),
            ),
          const Spacer(),
          const Text(
            '独立测试：不调用官方 App，不发送短信，不显示或保存验证凭据。',
            style: TextStyle(fontSize: 12, color: AppColors.body),
          ),
        ],
      ),
    ),
  );
}
