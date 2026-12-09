import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingyue_app/ui/login_page.dart';
import 'package:xingyue_app/models/app_state.dart';
import 'app_test.dart' show TestClient;

void main() {
  testWidgets('agreement links and persistent accessibility labels work', (
    tester,
  ) async {
    final state = AppState(TestClient())..starting = false;
    await tester.pumpWidget(MaterialApp(home: LoginPage(state: state)));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('同意登录说明与数据隐私'), findsOneWidget);
    final fields = tester.widgetList<TextFormField>(find.byType(TextFormField));
    expect(fields.length, 2);
    await tester.tap(find.text('《登录说明》'));
    await tester.pumpAndSettle();
    expect(find.text('登录说明'), findsOneWidget);
    await tester.tap(find.text('知道了'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('《数据与隐私》'));
    await tester.pumpAndSettle();
    expect(find.text('数据与隐私'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  for (final size in [const Size(360, 640), const Size(430, 932)]) {
    for (final scale in [1.0, 1.35]) {
      testWidgets('login fits $size at text scale $scale with keyboard', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final state = AppState(TestClient())..starting = false;
        await tester.pumpWidget(
          MaterialApp(
            builder: (c, child) => MediaQuery(
              data: MediaQuery.of(
                c,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: LoginPage(state: state),
          ),
        );
        await tester.pumpAndSettle();
        final context = tester.element(find.byType(Form));
        expect(MediaQuery.sizeOf(context), size);
        final circle = tester.getRect(find.byType(Checkbox));
        final first = tester.getRect(find.text('《登录说明》'));
        final last = tester.getRect(find.text('《数据与隐私》'));
        expect(first.center.dy, closeTo(last.center.dy, 1), reason: 'one line');
        expect(tester.widget<Text>(find.text('《登录说明》')).style?.fontSize, 11);
        // Visible circle to last bracket.
        expect(
          (circle.center.dx - 7 + last.right) / 2,
          closeTo(size.width / 2, 3),
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.byType(TextFormField).first);
        await tester.pumpAndSettle();
        tester.view.viewInsets = FakeViewPadding(bottom: 280);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('登录'));
        expect(tester.takeException(), isNull);
        tester.view.resetViewInsets();
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
