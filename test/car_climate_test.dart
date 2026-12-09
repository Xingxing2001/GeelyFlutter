import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xingyue_app/models/app_state.dart';
import 'package:xingyue_app/ui/car_view.dart';
import 'package:xingyue_app/ui/climate_page.dart';
import 'app_test.dart' show TestClient;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('car picture follows reports and treats unknown as closed', () {
    final s = AppState(TestClient());
    var l = CarLook.of(s);
    expect([l.lights, l.hood, l.trunk], [false, false, false]);
    expect([l.frontWindow, l.rearWindow, l.paint], [0, 0, null]);
    s.selected = {'vin': 'T', 'colorName': '莫高蓝'};
    s.status = {
      'runningStatus': {'loBeam': '1'},
      'drivingSafetyStatus': {'trunkOpenStatus': '1'},
      'climateStatus': {'winPosDriver': '100', 'winPosDriverRear': '255'},
    };
    l = CarLook.of(s);
    expect([l.lights, l.hood, l.trunk], [true, false, true]);
    expect([l.frontWindow, l.rearWindow], [1, 0]);
    expect(l.paint, carPaints['莫高蓝']);
  });

  test('paint names fall back by base colour, unknown keeps the photo', () {
    expect(paintFor('雪域白色'), isNotNull);
    expect(paintFor('蓝灰'), paintFor('灰'));
    expect(paintFor(''), isNull);
    expect(paintFor(null), isNull);
    expect(paintFor('X01'), isNull);
  });

  Future<double Function()> open(WidgetTester tester, {Size? size}) async {
    tester.view.physicalSize = size ?? const Size(410, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: ClimatePage(state: AppState(TestClient()))),
    );
    await tester.pumpAndSettle();
    return () => tester.widget<TempRuler>(find.byType(TempRuler)).value;
  }

  testWidgets('ruler, steps and presets agree and stay in range', (
    tester,
  ) async {
    final value = await open(tester);
    expect(value(), 24);
    await tester.drag(find.byType(TempRuler), const Offset(-60, 0));
    await tester.pumpAndSettle();
    expect(value(), greaterThan(24));
    await tester.fling(find.byType(TempRuler), const Offset(-400, 0), 4000);
    await tester.pumpAndSettle();
    expect(value(), climateMax);
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byIcon(Icons.add_rounded),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );
    // A press during the glide wins and is not overwritten by it.
    await tester.drag(find.byType(TempRuler), const Offset(60, 0));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(find.bySemanticsLabel('强冷 15.5 度'));
    await tester.pumpAndSettle();
    expect(value(), climateMin);
    await tester.tap(find.byTooltip('升高温度'));
    await tester.pumpAndSettle();
    expect(value(), 16);
    await tester.tapAt(
      tester.getCenter(find.byType(TempRuler)) +
          const Offset(TempRuler.tick * 4, 0),
    );
    await tester.pumpAndSettle();
    expect(value(), 18);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a press during any moment of a long glide wins', (tester) async {
    final value = await open(tester);
    for (final ms in [1, 16, 48, 96, 160, 240]) {
      await tester.tapAt(
        tester.getCenter(find.byType(TempRuler)) + const Offset(120, 0),
      );
      await tester.pump();
      await tester.pump(Duration(milliseconds: ms));
      await tester.tap(find.bySemanticsLabel('强冷 15.5 度'));
      await tester.pumpAndSettle();
      expect(value(), climateMin, reason: '$ms ms');
      await tester.tap(find.bySemanticsLabel('舒适 24.0 度'));
      await tester.pumpAndSettle();
      expect(value(), 24);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('confirmation states the temperature left on screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(410, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final state = AppState(
      TestClient()..session = {'account': {}, 'phone': '13800000000'},
    )..starting = false;
    await state.reload();
    await tester.pumpWidget(MaterialApp(home: ClimatePage(state: state)));
    await tester.pumpAndSettle();
    state.selected = {...state.selected!, 'ownerFlag': true};
    state.capability = {'C_ZAF_1': 'Y'};
    state.status['basic']['speed'] = '0';
    state.notifyListeners();
    await tester.pumpAndSettle();
    await tester.tapAt(
      tester.getCenter(find.byType(TempRuler)) + const Offset(120, 0),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.textContaining('开启空调'));
    await tester.pumpAndSettle();
    final shown = tester.widget<TempRuler>(find.byType(TempRuler)).value;
    expect(find.text('确认开启空调？'), findsOneWidget);
    expect(
      find.textContaining('目标 ${shown.toStringAsFixed(1)} °C'),
      findsOneWidget,
    );
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(tester.widget<TempRuler>(find.byType(TempRuler)).value, shown);
    await tester.pumpWidget(const SizedBox());
  });

  for (final size in [const Size(360, 640), const Size(430, 932)]) {
    testWidgets('climate fits $size with large text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, size: size);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
