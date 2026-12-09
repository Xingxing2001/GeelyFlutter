import 'dart:async';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import '../services/native_captcha.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../api/geely_client.dart';
import '../models/app_state.dart';
import 'design.dart';
import 'settings_pages.dart';
import 'components.dart';
import 'app_background.dart';
import 'appearance_page.dart';

class LoginPage extends StatefulWidget {
  final AppState state;
  const LoginPage({super.key, required this.state});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final phone = TextEditingController(), code = TextEditingController();
  final form = GlobalKey<FormState>();
  bool busy = false, agreed = false;
  String? error;
  DateTime? resendAt;
  Timer? timer;
  int get remaining => resendAt == null
      ? 0
      : resendAt!.difference(DateTime.now()).inSeconds.clamp(0, 60);
  @override
  void dispose() {
    phone.dispose();
    code.dispose();
    timer?.cancel();
    super.dispose();
  }

  bool checkPhone() {
    if (!RegExp(r'^1\d{10}$').hasMatch(phone.text.trim())) {
      setState(() => error = '请输入正确的 11 位手机号');
      return false;
    }
    if (!agreed) {
      setState(() => error = '请先阅读并同意登录说明');
      return false;
    }
    return true;
  }

  Future<void> sendSms() async {
    if (busy || remaining > 0 || !checkPhone()) {
      return;
    }
    final mobile = phone.text.trim();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final config = await widget.state.client.captchaConfig();
      if (!mounted) {
        return;
      }
      FocusScope.of(context).unfocus();
      final Json? proof;
      if (defaultTargetPlatform == TargetPlatform.android) {
        proof = await NativeCaptcha.verify(config);
      } else {
        proof = await showModalBottomSheet<Json>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Theme.of(context).colorScheme.surface,
          useSafeArea: true,
          builder: (_) => CaptchaSheet(config: config),
        );
      }
      if (proof == null) {
        return;
      }
      await widget.state.client.sendSms(mobile, proof);
      if (!mounted) {
        return;
      }
      resendAt = DateTime.now().add(const Duration(seconds: 60));
      timer?.cancel();
      timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() {});
        }
        if (remaining == 0) {
          timer?.cancel();
        }
      });
      toast(context, '验证码已发送', success: true);
    } catch (e) {
      if (mounted) {
        setState(() => error = '$e');
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> login() async {
    if (busy || !checkPhone() || !(form.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.state.login(phone.text.trim(), code.text.trim());
    } catch (e) {
      if (mounted) {
        setState(() => error = '$e');
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  void loginInfo() => showMessage(
    context,
    '登录说明',
    '本客户端为个人开发的非官方工具。手机号与验证码直接提交至吉利服务，登录会话加密保存在本机。退出登录会清除本机会话与本机记录。',
  );

  InputDecoration fieldDecoration(
    String hint, {
    Widget? prefix,
    Widget? suffix,
  }) => InputDecoration(
    labelText: hint == '请输入手机号' ? '手机号' : '短信验证码',
    floatingLabelBehavior: FloatingLabelBehavior.never,
    hintText: hint,
    hintStyle: TextStyle(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      fontSize: 15,
    ),
    isDense: true,
    constraints: const BoxConstraints(minHeight: 52),
    filled: true,
    fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
    prefixIcon: prefix,
    suffixIcon: suffix,
    prefixIconConstraints: const BoxConstraints(minWidth: 48, minHeight: 52),
    suffixIconConstraints: const BoxConstraints(minWidth: 48, minHeight: 52),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide.none,
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(
        color: Theme.of(context).colorScheme.primary,
        width: 1.2,
      ),
    ),
    disabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide.none,
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: Theme.of(context).colorScheme.error),
    ),
  );
  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: Theme.of(context).brightness == Brightness.dark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark,
    child: Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      resizeToAvoidBottomInset: true,
      body: LayoutBuilder(
        builder: (context, box) {
          final keyboard = View.of(context).viewInsets.bottom > 0;
          final top = MediaQuery.paddingOf(context).top;
          final screenHeight = MediaQuery.sizeOf(context).height;
          final heroHeight = (screenHeight * .74).clamp(460.0, 820.0);
          return Stack(
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: heroHeight,
                child: AppBackground(
                  store: widget.state.appearance,
                  style: BackdropStyle.login,
                ),
              ),
              SafeArea(
                bottom: true,
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight:
                          (box.maxHeight -
                                  top -
                                  MediaQuery.paddingOf(context).bottom)
                              .clamp(0, double.infinity),
                    ),
                    child: IntrinsicHeight(
                      child: Form(
                        key: form,
                        child: AutofillGroup(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(height: keyboard ? 18 : 34),
                              if (!keyboard) ...[
                                const BrandLogo(width: 104),
                                const SizedBox(height: 22),
                              ],
                              Text('Hello,', style: type(46)),
                              const SizedBox(height: 13),
                              Text(
                                '欢迎来到伟大的AGI时代',
                                style: type(22, weight: FontWeight.w500),
                              ),
                              SizedBox(
                                height: keyboard
                                    ? 36
                                    : (screenHeight * .09).clamp(40.0, 92.0),
                              ),
                              Semantics(
                                header: true,
                                child: Text(
                                  '验证码登录',
                                  style: type(23, weight: FontWeight.w500),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                width: 30,
                                height: 3,
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.primary,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              const SizedBox(height: 27),
                              TextFormField(
                                controller: phone,
                                enabled: !busy,
                                keyboardType: TextInputType.phone,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [
                                  AutofillHints.telephoneNumberNational,
                                ],
                                style: type(16),
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(11),
                                ],
                                onChanged: (_) => setState(() {}),
                                decoration: fieldDecoration(
                                  '请输入手机号',
                                  prefix: SizedBox(
                                    width: 62,
                                    height: 52,
                                    child: Center(
                                      child: Text(
                                        '+86',
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ),
                                  suffix: phone.text.isEmpty
                                      ? null
                                      : IconButton(
                                          tooltip: '清空手机号',
                                          onPressed: busy
                                              ? null
                                              : () {
                                                  phone.clear();
                                                  setState(() {});
                                                },
                                          icon: const Icon(
                                            Icons.cancel_outlined,
                                            size: 18,
                                            color: Color(0xffa6afb6),
                                          ),
                                        ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: code,
                                enabled: !busy,
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.done,
                                autofillHints: const [
                                  AutofillHints.oneTimeCode,
                                ],
                                style: type(16),
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(6),
                                ],
                                validator: (v) =>
                                    RegExp(r'^\d{6}$').hasMatch(v ?? '')
                                    ? null
                                    : '请输入 6 位短信验证码',
                                decoration: fieldDecoration(
                                  '请输入验证码',
                                  suffix: Padding(
                                    padding: const EdgeInsets.only(right: 7),
                                    child: TextButton(
                                      onPressed: busy || remaining > 0
                                          ? null
                                          : sendSms,
                                      child: Text(
                                        remaining > 0
                                            ? '${remaining}s 后重发'
                                            : '获取验证码',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: busy || remaining > 0
                                              ? Theme.of(
                                                  context,
                                                ).colorScheme.onSurfaceVariant
                                              : Theme.of(
                                                  context,
                                                ).colorScheme.primary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                onFieldSubmitted: (_) => login(),
                              ),
                              if (error != null || widget.state.error != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Semantics(
                                    liveRegion: true,
                                    child: Text(
                                      error ?? widget.state.error!,
                                      style: type(
                                        12,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.error,
                                      ),
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 25),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size.fromHeight(54),
                                ),
                                onPressed: busy ? null : login,
                                child: busy
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Text(
                                        '登录',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                              ),
                              const SizedBox(height: 16),
                              const SizedBox(height: 35),
                              const Spacer(),
                              Padding(
                                padding: const EdgeInsets.only(
                                  bottom: 22,
                                  top: 12,
                                ),
                                child: Center(
                                  // One line at any width; shrinks before it wraps.
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    // Offsets the blank left of the circle.
                                    child: Padding(
                                      padding: const EdgeInsets.only(right: 11),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          SizedBox(
                                            width: 44,
                                            height: 44,
                                            child: Transform.scale(
                                              scale: .8,
                                              transformHitTests: false,
                                              child: Checkbox(
                                                value: agreed,
                                                semanticLabel: '同意登录说明与数据隐私',
                                                onChanged: busy
                                                    ? null
                                                    : (v) => setState(
                                                        () => agreed = v!,
                                                      ),
                                                visualDensity:
                                                    VisualDensity.compact,
                                                shape: const CircleBorder(),
                                                activeColor: Theme.of(
                                                  context,
                                                ).colorScheme.primary,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            '我已阅读并同意',
                                            style: type(
                                              11,
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.onSurfaceVariant,
                                            ),
                                          ),
                                          _agreementLink('《登录说明》', loginInfo),
                                          Text(
                                            '和',
                                            style: type(
                                              11,
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.onSurfaceVariant,
                                            ),
                                          ),
                                          _agreementLink(
                                            '《数据与隐私》',
                                            () => pushPage(
                                              context,
                                              const PrivacyPage(),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: MediaQuery.paddingOf(context).top + 12,
                right: 14,
                child: IconButton(
                  tooltip: '显示与外观',
                  onPressed: () => pushPage(
                    context,
                    AppearancePage(store: widget.state.appearance),
                  ),
                  icon: const Icon(Icons.contrast_rounded),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
  Widget _agreementLink(String label, VoidCallback onTap) => Semantics(
    button: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Text(
          label,
          style: type(11, color: Theme.of(context).colorScheme.primary),
        ),
      ),
    ),
  );
}

class CaptchaSheet extends StatefulWidget {
  final Json config;
  const CaptchaSheet({super.key, required this.config});
  @override
  State<CaptchaSheet> createState() => _CaptchaSheetState();
}

class _CaptchaSheetState extends State<CaptchaSheet> {
  late final WebViewController controller;
  bool received = false;
  String? error;
  @override
  void initState() {
    super.initState();
    final api = widget.config['apiServer']?.toString().replaceAll(
      RegExp(r'/$'),
      '',
    );
    if (api != 'https://captcha4.geely.com') {
      error = '验证服务配置异常，请关闭后重试';
      return;
    }
    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'Verification',
        onMessageReceived: (message) {
          if (received || !mounted) {
            return;
          }
          try {
            final value = jsonDecode(message.message);
            if (value['pass_token'] == null) {
              return;
            }
            received = true;
            Navigator.pop(context, Map<String, dynamic>.from(value));
          } catch (_) {
            setState(() => error = '验证数据异常，请关闭后重试');
          }
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            final host = uri?.host ?? '';
            return uri?.scheme == 'https' &&
                    (host == 'captcha4.geely.com' ||
                        host == 'geetest.com' ||
                        host.endsWith('.geetest.com'))
                ? NavigationDecision.navigate
                : NavigationDecision.prevent;
          },
        ),
      )
      ..loadHtmlString(
        '''<!doctype html><html><meta name="viewport" content="width=device-width,initial-scale=1"><style>body{font:14px sans-serif;color:#71818d;margin:20px 12px}#state{margin-bottom:24px}</style><div id="state">正在加载图形验证…</div><div id="captcha"></div><script>
function fail(){document.getElementById('state').textContent='验证加载失败，请关闭后重试';}
var timer=setTimeout(fail,20000);
function boot(){try{var init=window.initGeetest4||window.initGeetest;if(!init){fail();return;}init({captchaId:${jsonEncode(widget.config['captchaId'])},product:'float',language:'zho',clientType:'web',protocol:'https://',apiServers:['captcha4.geely.com'],staticServers:['captcha4.geely.com']},function(c){c.appendTo('#captcha').onReady(function(){clearTimeout(timer);document.getElementById('state').textContent='请完成下方验证';}).onSuccess(function(){Verification.postMessage(JSON.stringify(c.getValidate()));}).onError(fail);});}catch(e){fail();}}
</script><script src="https://captcha4.geely.com/www/gt4.js" onload="boot()" onerror="fail()"></script></html>''',
        baseUrl: 'https://captcha4.geely.com/',
      );
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 490,
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 10, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '完成验证后发送短信',
                  style: type(18, weight: FontWeight.w600),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
        Expanded(
          child: error == null
              ? WebViewWidget(controller: controller)
              : Center(child: Text(error!)),
        ),
      ],
    ),
  );
}
