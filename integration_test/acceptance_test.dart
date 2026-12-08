import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:xingyue_app/api/geely_client.dart';
import 'package:xingyue_app/models/app_state.dart';
import 'package:xingyue_app/main.dart';
import 'package:xingyue_app/ui/amap_view.dart';
import 'package:xingyue_app/ui/components.dart';
import 'package:xingyue_app/ui/control_pages.dart';
import 'package:xingyue_app/ui/climate_page.dart';
import 'package:xingyue_app/ui/map_page.dart';
import 'package:xingyue_app/ui/record_pages.dart';
import 'package:xingyue_app/ui/settings_pages.dart';
import 'package:xingyue_app/ui/share_pages.dart';
import 'package:xingyue_app/ui/vehicle_pages.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'native acceptance with stored official account; no physical vehicle command is sent',
    (tester) async {
      final state = AppState(GeelyClient());
      await state.initialize();
      expect(
        state.loggedIn,
        true,
        reason: 'Requires the already authorized stored account',
      );
      expect(state.selected, isNotNull);
      await tester.pumpWidget(XingyueApp(state: state));
      await tester.pumpAndSettle(const Duration(milliseconds: 200));
      expect(
        find.text('72'),
        findsWidgets,
      ); // The current authorized test vehicle's reported range.
      final results = <String, dynamic>{
        'official_session_restored': true,
        'official_status_visible': state.status.isNotEmpty,
      };
      Future<void> open(Widget page) async {
        final context = tester.element(find.byType(AppShell));
        pushPage(context, page);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);
      }

      Future<void> back() async {
        final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
        nav.pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
      }

      for (final page in [
        ControlsPage(state: state),
        ClimatePage(state: state),
        WindowsPage(state: state),
        FindCarPage(state: state),
        HealthPage(state: state),
        VehiclesPage(state: state),
        SettingsPage(state: state),
        const PrivacyPage(),
        const HelpPage(),
        RecordsPage(state: state, fuel: true),
      ]) {
        await open(page);
        results[page.runtimeType.toString()] = tester.takeException() == null;
        await back();
      }
      final before = state.garage.records('expenses', state.vin).length;
      await open(RecordsPage(state: state));
      await tester.tap(find.text('记一笔费用'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '0.01');
      final note = find.byType(TextFormField).last;
      await tester.enterText(note, '验收临时记录');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      final record = state.garage
          .records('expenses', state.vin)
          .firstWhere((r) => r['note'] == '验收临时记录');
      results['local_record_saved'] =
          state.garage.records('expenses', state.vin).length == before + 1;
      await state.garage.remove('expenses', '${record['id']}');
      results['local_record_cleaned'] =
          state.garage.records('expenses', state.vin).length == before;
      await back();
      await open(Scaffold(body: MapPage(state: state, standalone: true)));
      var ready = false;
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 500));
        final maps = find.byType(AmapView);
        if (maps.evaluate().isNotEmpty &&
            tester.state<AmapViewState>(maps.first).ready) {
          ready = true;
          break;
        }
      }
      results['amap_js_ready'] = ready;
      expect(ready, true);
      expect(find.text('导航过去'), findsOneWidget);
      await back();
      await open(SharingPage(state: state));
      await tester.pump(const Duration(seconds: 3));
      results['sharing_read_page'] = find
          .text('让信任的人一起用车')
          .evaluate()
          .isNotEmpty;
      await back();
      await open(NotificationsPage(state: state));
      await tester.pump(const Duration(seconds: 3));
      results['message_read_page'] = find.text('车辆通知').evaluate().isNotEmpty;
      await back();
      binding.reportData = results;
      debugPrint('ACCEPTANCE ${jsonEncode(results)}');
      await tester.pumpWidget(const SizedBox());
    },
  );
}
