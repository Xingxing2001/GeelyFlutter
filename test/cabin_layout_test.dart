import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingyue_app/models/app_state.dart';
import 'package:xingyue_app/ui/climate_page.dart';
import 'package:xingyue_app/ui/seat_page.dart';
import 'app_test.dart' show TestClient;

void main() {
  for (final size in [const Size(360, 640), const Size(390, 844)]) {
    for (final seat in [false, true]) {
      testWidgets(
        '${seat ? 'seat' : 'climate'} controls fit $size without scrolling',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final state = AppState(TestClient())..starting = false;
          await tester.pumpWidget(
            MaterialApp(
              home: seat ? SeatPage(state: state) : ClimatePage(state: state),
            ),
          );
          await tester.pumpAndSettle();
          for (final scroll in tester.stateList<ScrollableState>(
            find.byType(Scrollable),
          )) {
            if (scroll.position.axis == Axis.vertical) {
              expect(scroll.position.maxScrollExtent, 0);
            }
          }
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }
}
