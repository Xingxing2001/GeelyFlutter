import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingyue_app/models/app_state.dart';
import 'package:xingyue_app/ui/control_pages.dart';
import 'package:xingyue_app/ui/profile_page.dart';
import 'package:xingyue_app/ui/car_color_page.dart';
import 'package:xingyue_app/ui/climate_page.dart';
import 'package:xingyue_app/ui/seat_page.dart';
import 'package:xingyue_app/ui/record_pages.dart';
import 'package:xingyue_app/ui/settings_pages.dart';
import 'package:xingyue_app/ui/trip_pages.dart';
import 'package:xingyue_app/ui/fence_pages.dart';
import 'package:xingyue_app/ui/vehicle_pages.dart';
import 'package:xingyue_app/ui/ownership_pages.dart';
import 'app_test.dart' show TestClient;
import 'package:xingyue_app/ui/design.dart';

void main() {
  testWidgets('vehicle entry cards expose buttons and navigate back', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      final state = AppState(TestClient())..starting = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ControlEntryCards(state: state)),
        ),
      );
      await tester.pumpAndSettle();
      for (final entry in [('门窗', WindowsPage), ('车辆健康', HealthPage)]) {
        final label = find.text(entry.$1);
        expect(
          tester.getSemantics(label),
          matchesSemantics(
            isButton: true,
            hasTapAction: true,
            isFocusable: true,
            hasFocusAction: true,
            label: entry.$1 == '门窗'
                ? '门窗\n车窗 · 天窗 · 遮阳帘'
                : '车辆健康\n胎压 · 电瓶 · 保养',
          ),
        );
        await tester.tap(label);
        await tester.pumpAndSettle();
        expect(find.byType(entry.$2), findsOneWidget);
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await tester.pumpAndSettle();
        expect(find.byType(ControlEntryCards), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    } finally {
      semantics.dispose();
    }
  });
  for (final brightness in Brightness.values) {
    for (final width in [360.0, 430.0]) {
      testWidgets(
        'expanded pages render and navigate at width $width $brightness',
        (tester) async {
          tester.view.physicalSize = Size(width, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final client = TestClient()
            ..session = {
              'account': {'token': 'test'},
              'phone': '13800000000',
            };
          final s = AppState(client)..starting = false;
          await s.reload();
          final pages = [
            ProfilePage(state: s),
            ControlsPage(state: s),
            ClimatePage(state: s),
            SeatPage(state: s),
            CarColorPage(state: s),
            WindowsPage(state: s),
            FindCarPage(state: s),
            HealthPage(state: s),
            MonthlyReportPage(state: s),
            MaintenanceReminderPage(state: s),
            RecordsPage(state: s),
            RecordsPage(state: s, fuel: true),
            SettingsPage(state: s),
            TripsPage(state: s),
            FenceListPage(state: s),
            FenceEventsPage(state: s),
            VehiclesPage(state: s),
            const PrivacyPage(),
            const HelpPage(),
          ];
          for (final page in pages) {
            await tester.pumpWidget(
              MaterialApp(
                theme: appTheme(brightness),
                home: Scaffold(body: page),
              ),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: '${page.runtimeType} at $width',
            );
          }
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }
  testWidgets(
    'expense editor validates invalid input and saves only valid local records',
    (tester) async {
      tester.view.physicalSize = const Size(410, 950);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final s = AppState(
        TestClient()..session = {'account': {}, 'phone': '13800000000'},
      )..starting = false;
      await s.reload();
      await tester.pumpWidget(MaterialApp(home: RecordsPage(state: s)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('记一笔费用'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.text('请输入有效金额'), findsOneWidget);
      expect(s.garage.records('expenses', s.vin), isEmpty);
      await tester.enterText(find.byType(TextFormField).first, '18.50');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(s.garage.records('expenses', s.vin).single['amount'], 18.5);
      expect(tester.takeException(), isNull);
    },
  );
}
