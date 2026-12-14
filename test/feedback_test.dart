import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xingyue_app/ui/components.dart';
import 'package:xingyue_app/ui/design.dart';

void main() {
  tearDown(TopNotice.clear);
  for (final brightness in Brightness.values) {
    testWidgets('dialogs fit small screens with large text $brightness', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 560);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(brightness),
          home: const Scaffold(body: SizedBox()),
        ),
      );
      final c = tester.element(find.byType(Scaffold));
      final result = confirm(
        c,
        '退出登录？',
        '将清除本机登录会话、缓存、围栏和记录。' * 5,
        action: '退出',
        danger: true,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('退出'));
      await tester.pumpAndSettle();
      expect(await result, isTrue);
      final dismissed = confirm(c, '确认？', '点空白处等于取消');
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(await dismissed, isFalse);
    });
  }

  testWidgets('notice replaces the previous one and lets taps through', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.dark),
        home: Scaffold(
          body: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => taps++,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    final c = tester.element(find.byType(GestureDetector).first);
    toast(c, '第一条');
    toast(c, '第二条', success: true);
    await tester.pumpAndSettle();
    expect(find.text('第一条'), findsNothing);
    await tester.tapAt(tester.getCenter(find.text('第二条')));
    expect(taps, 1);
    await tester.pump();
    expect(find.text('第二条'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('第二条'), findsNothing);
  });
  for (final message in ['验证码已发送', '指令已下发，等待车辆响应']) {
    testWidgets(
      '$message automatically clears quickly and outside taps dismiss it',
      (tester) async {
        var taps = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        );
        final c = tester.element(find.byType(Scaffold));
        toast(c, message, success: message == '验证码已发送' ? true : null);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text(message), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 1200));
        expect(find.text(message), findsNothing);
        toast(c, message);
        await tester.pump();
        await tester.tapAt(const Offset(12, 12));
        await tester.pump();
        expect(find.text(message), findsNothing);
        expect(taps, 1);
        toast(c, '新结果');
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('新结果'), findsOneWidget);
        TopNotice.clear();
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'failure text stays readable briefly then clears without blocking navigation',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: SizedBox.expand())),
      );
      final c = tester.element(find.byType(Scaffold));
      toast(c, '执行失败，请本地启动车辆后重试', success: false);
      await tester.pump(const Duration(milliseconds: 1500));
      expect(find.text('执行失败，请本地启动车辆后重试'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('执行失败，请本地启动车辆后重试'), findsNothing);
    },
  );
}
