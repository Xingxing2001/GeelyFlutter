import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingyue_app/ui/car_view.dart';

void main() {
  Finder lights() => find.byWidgetPredicate(
    (w) =>
        w is CustomPaint && w.painter.runtimeType.toString() == '_LightPainter',
  );
  testWidgets(
    'a hidden matching car flashes on return, unrelated cars do not',
    (tester) async {
      final visible = ValueNotifier(false);
      addTearDown(visible.dispose);
      addTearDown(() => carFlash.value = null);
      await tester.pumpWidget(
        MaterialApp(
          home: ValueListenableBuilder<bool>(
            valueListenable: visible,
            builder: (_, on, _) => Column(
              children: [
                TickerMode(
                  enabled: on,
                  child: SizedBox(
                    height: 150,
                    child: CarView(CarLook(), flashVin: 'A'),
                  ),
                ),
                SizedBox(height: 150, child: CarView(CarLook(), flashVin: 'B')),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      carFlash.value = (vin: 'A', at: DateTime.now());
      await tester.pump(const Duration(milliseconds: 200));
      expect(lights(), findsNothing);
      visible.value = true;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(lights(), findsNWidgets(2));
      await tester.pumpAndSettle();
      expect(lights(), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('reduced motion keeps the model still on a flash response', (
    tester,
  ) async {
    addTearDown(() => carFlash.value = null);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: SizedBox(
            height: 200,
            child: CarView(CarLook(), flashVin: 'A'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    carFlash.value = (vin: 'A', at: DateTime.now());
    await tester.pump(const Duration(milliseconds: 200));
    expect(lights(), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
