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

  test('dial maps positions to temperature and ignores the gap', () {
    expect(TempDial.valueAt(const Offset(150, 20)), closeTo(22, .01));
    expect(TempDial.valueAt(const Offset(150, 280)), isNull);
    expect(TempDial.valueAt(const Offset(150, 150)), isNull);
  });

  testWidgets('dial drag stays in range and never jumps across the gap', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(410, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: ClimatePage(state: AppState(TestClient()))),
    );
    double value() => tester.widget<TempDial>(find.byType(TempDial)).value;
    for (var i = 0; i < 12; i++) {
      await tester.tap(find.byTooltip('升高温度'));
    }
    await tester.pumpAndSettle();
    expect(value(), 28.5);
    final o = tester.getTopLeft(find.byType(TempDial));
    // From the warm end towards the cold end through the gap.
    await tester.dragFrom(o + const Offset(236, 236), const Offset(-172, 0));
    await tester.pumpAndSettle();
    expect(value(), greaterThan(22));
    await tester.pumpWidget(const SizedBox());
  });
}
