import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingyue_app/api/geely_client.dart';
import 'package:xingyue_app/main.dart';
import 'package:xingyue_app/models/app_state.dart';
import 'app_test.dart' show TestClient, review;

class LoginClient extends TestClient {
  bool reject = false;
  @override
  Future<void> login(String phone, String code) async {
    if (reject) {
      throw const GeelyException('验证码错误');
    }
    session = {
      'account': {'token': 'test'},
      'phone': phone,
    };
  }
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  setUpAll(() async {
    if (const bool.fromEnvironment('REVIEW_SHOTS')) {
      for (final family in ['sans-serif', 'Roboto']) {
        final bytes = await File(
          '/System/Library/Fonts/Supplemental/Arial Unicode.ttf',
        ).readAsBytes();
        await (FontLoader(
          family,
        )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
      }
      final bytes = await File(
        '/Users/kyran/Library/Developer/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      ).readAsBytes();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
  });
  testWidgets(
    'fresh login shows a short success notice once; refresh does not reopen it',
    (tester) async {
      tester.view.physicalSize = const Size(410, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = AppState(LoginClient())..starting = false;
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('review'),
          child: XingyueApp(state: state),
        ),
      );
      await tester.pumpAndSettle();
      await state.login('13800000000', '123456');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('登录成功'), findsOneWidget);
      expect(find.text('开始用车'), findsNothing);
      await tester.runAsync(
        () => precacheImage(
          const AssetImage('assets/images/car.png'),
          tester.element(find.byType(AppShell)),
        ),
      );
      await tester.pump();
      await review(tester, 'login-success-0.3.7');
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await state.reload();
      await tester.pumpAndSettle();
      expect(find.text('登录成功'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('restored session does not show a fresh-login dialog', (
    tester,
  ) async {
    final client = LoginClient()
      ..session = {'account': {}, 'phone': '13800000000'};
    final state = AppState(client)..starting = false;
    await state.reload();
    await tester.pumpWidget(XingyueApp(state: state));
    await tester.pumpAndSettle();
    expect(find.text('登录成功'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('logout clears the success notice and returns to login', (
    tester,
  ) async {
    final state = AppState(LoginClient())..starting = false;
    await tester.pumpWidget(XingyueApp(state: state));
    await tester.pumpAndSettle();
    await state.login('13800000000', '123456');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('登录成功'), findsOneWidget);
    await state.logout();
    await tester.pumpAndSettle();
    expect(find.text('登录成功'), findsNothing);
    expect(find.bySemanticsLabel('验证码登录'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  test('failed login cannot schedule success notice', () async {
    final state = AppState(LoginClient()..reject = true);
    await expectLater(
      state.login('13800000000', '000000'),
      throwsA(isA<GeelyException>()),
    );
    expect(state.loginNoticePending, false);
    expect(state.loggedIn, false);
  });
}
