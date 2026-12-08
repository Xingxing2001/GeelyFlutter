import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xingyue_app/models/app_state.dart';
import 'package:xingyue_app/ui/control_pages.dart';
import 'package:xingyue_app/ui/design.dart';
import 'package:xingyue_app/ui/lock_slider.dart';
import 'package:xingyue_app/ui/seat_page.dart';
import 'app_test.dart' show TestClient;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('slider needs a full drag from the knob', (tester) async {
    final fired = <bool>[];
    Future<void> build(bool enabled) => tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.dark),
        home: Scaffold(
          body: Center(
            child: LockSlider(
              locked: true,
              enabled: enabled,
              onLock: fired.add,
            ),
          ),
        ),
      ),
    );
    await build(true);
    final slider = find.byType(LockSlider);
    Future<void> drag(Offset start, double dx) async {
      await tester.dragFrom(start, Offset(dx, 0));
      await tester.pumpAndSettle();
    }

    final mid = tester.getCenter(slider);
    await drag(mid, 180); // partial
    await drag(mid, 4); // tap-like
    await drag(mid + const Offset(-300, 0), 700); // not on the knob
    expect(fired, isEmpty);
    await drag(mid, 600);
    await drag(mid, -600);
    expect(fired, [false, true]); // right unlocks, left locks
    final g = await tester.startGesture(mid); // pulled back before release
    await g.moveBy(const Offset(390, 0));
    await g.moveBy(const Offset(-250, 0));
    await g.up();
    await tester.pumpAndSettle();
    expect(fired.length, 2);
    // Interrupted by the system while fully dragged.
    final held = await tester.startGesture(mid);
    await held.moveBy(const Offset(200, 0));
    await held.moveBy(const Offset(300, 0));
    await held.cancel();
    await tester.pumpAndSettle();
    expect(fired.length, 2);
    await build(false);
    await drag(mid, 600);
    expect(fired.length, 2);
    expect(tester.takeException(), isNull);
  });

  test('gesture skips the dialog only with a fresh stationary report', () {
    AppState parked() => AppState(TestClient())
      ..fetchedAt = DateTime.now()
      ..status = {
        'basic': {'speed': '0'},
      };
    expect(freshlyParked(parked()), isTrue);
    expect(freshlyParked(parked()..busy = true), isFalse);
    expect(freshlyParked(parked()..cached = true), isFalse);
    expect(freshlyParked(parked()..error = 'offline'), isFalse);
    expect(freshlyParked(parked()..status = {}), isFalse);
    expect(
      freshlyParked(
        parked()
          ..fetchedAt = DateTime.now().subtract(const Duration(minutes: 5)),
      ),
      isFalse,
    );
  });

  test('seat page exposes only commands in the official protocol', () {
    expect(seatTarget(SeatMode.heat, 0), 'SH.11');
    expect(seatTarget(SeatMode.heat, 1), 'SH.19');
    expect(seatTarget(SeatMode.vent, 0), 'SV.11');
    expect(seatTarget(SeatMode.vent, 1), isNull);
    expect(seatTarget(SeatMode.massage, 0), isNull);
    expect(seatTarget(SeatMode.massage, 1), isNull);
  });
}
