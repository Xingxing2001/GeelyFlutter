import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingyue_app/main.dart';
import 'package:xingyue_app/models/app_state.dart';
import 'package:xingyue_app/ui/design.dart';
import 'package:xingyue_app/ui/vehicle_pages.dart';
import 'package:xingyue_app/ui/record_pages.dart';
import 'package:xingyue_app/ui/journey_review_page.dart';
import 'package:xingyue_app/ui/owner_hub.dart';
import 'package:xingyue_app/ui/trip_pages.dart';
import 'app_test.dart' show review;
import 'refinement_ui_test.dart' show RefineClient;

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  setUpAll(() async {
    if (!const bool.fromEnvironment('REVIEW_SHOTS')) return;
    for (final family in ['sans-serif', 'Roboto']) {
      await (FontLoader(family)..addFont(
            Future.value(
              ByteData.sublistView(
                await File(
                  '/System/Library/Fonts/Supplemental/Arial Unicode.ttf',
                ).readAsBytes(),
              ),
            ),
          ))
          .load();
    }
    await (FontLoader('MaterialIcons')..addFont(
          Future.value(
            ByteData.sublistView(
              await File(
                '/Users/kyran/Library/Developer/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
              ).readAsBytes(),
            ),
          ),
        ))
        .load();
  });
  for (final brightness in Brightness.values) {
    for (final scale in [1.0, 1.35]) {
      testWidgets('owner pages $brightness $scale', (tester) async {
        tester.view.physicalSize = const Size(390, 900);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final client = RefineClient()
          ..session = {'account': {}, 'phone': '13800000000'};
        final state = AppState(client)..starting = false;
        await state.garage.open('test');
        await state.reload();
        state.status['additionalMaintenanceStatus'] = {
          ...state.status['additionalMaintenanceStatus'],
          'tyreStatusDriver': '247.14',
          'tyreStatusPassenger': '248.51',
          'tyreStatusDriverRear': '249.88',
          'tyreStatusPassengerRear': '245.76',
          'tyreTempDriver': '41',
          'tyrePreWarningDriver': '0',
          'tyreTempWarningDriver': '0',
        };
        Future<void> show(Widget page, String name) async {
          await tester.pumpWidget(
            RepaintBoundary(
              key: const ValueKey('review'),
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: appTheme(brightness),
                home: Scaffold(body: page),
              ),
            ),
          );
          await tester.pumpAndSettle();
          if (scale == 1) {
            await review(tester, '$name-${brightness.name}-0.8.0');
          }
          expect(tester.takeException(), isNull);
        }

        await show(HealthPage(state: state), 'health');
        await tester.scrollUntilVisible(
          find.text('2.47'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('2.47'), findsOneWidget);
        await tester.ensureVisible(find.text('左前轮'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('左前轮'));
        await tester.pumpAndSettle();
        expect(find.text('2.47 bar'), findsOneWidget);
        Navigator.of(tester.element(find.text('2.47 bar'))).pop();
        await tester.pumpAndSettle();
        await show(JourneyReviewPage(state: state), 'journey');
        expect(find.text('64.0 km'), findsAtLeastNWidgets(1));
        state.selected = null;
        state.cars = [];
        state.notifyListeners();
        await tester.pumpAndSettle();
        expect(find.text('64.0 km'), findsNothing);
        await state.reload();
        await state.garage.saveFuel(state.vin, {
          'id': '1',
          'time': '2026-12-01',
          'liters': 50,
          'amount': 380,
          'odometer': 1000,
          'fullTank': true,
        });
        await state.garage.saveFuel(state.vin, {
          'id': '2',
          'time': '2026-12-03',
          'liters': 45,
          'amount': 340,
          'odometer': 1500,
          'fullTank': true,
        });
        await show(RecordsPage(state: state), 'ledger');
        expect(find.text('9.0 L/100km'), findsAtLeastNWidgets(1));
        await show(OwnerHub(state: state), 'owner');
        await show(TripsPage(state: state), 'official-trips');
        expect(find.text('本机记录'), findsNothing);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
  testWidgets('hide car keeps gauge and default centre tab', (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = AppState(
      RefineClient()..session = {'account': {}, 'phone': '13800000000'},
    )..starting = false;
    await state.garage.open('test');
    await state.reload();
    await tester.pumpWidget(XingyueApp(state: state));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('查看车辆健康'), findsOneWidget);
    final selected = tester.widget<Semantics>(find.bySemanticsLabel('爱车'));
    expect(selected.properties.selected, true);
    await state.garage.setPreference('hideCar', true);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('查看车辆健康'), findsNothing);
    expect(find.bySemanticsLabel('油量 65%'), findsOneWidget);
    expect(find.text('一键强热'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'cold-start refuel prompt is once and deferred record is editable',
    (tester) async {
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = AppState(
        RefineClient()..session = {'account': {}, 'phone': '13800000000'},
      )..starting = false;
      await state.garage.open('test');
      await state.reload();
      final event = {
        'id': 'test-refuel',
        'vin': state.vin,
        'beforePercent': 50,
        'afterPercent': 70,
        'reportAt': '2026-12-08T12:00:00',
        'odometer': 1500,
        'prompted': false,
      };
      state.garage.data['fuelEvents'] = [event];
      await state.garage.save();
      await tester.pumpWidget(XingyueApp(state: state));
      await tester.pumpAndSettle();
      expect(find.text('检测到您加油了'), findsOneWidget);
      await tester.tap(find.text('稍后'));
      await tester.pumpAndSettle();
      state.notifyListeners();
      await tester.pumpAndSettle();
      expect(find.text('检测到您加油了'), findsNothing);
      stateNavigator(state).currentState!.push(
        MaterialPageRoute(
          builder: (_) => RecordsPage(state: state, fuel: true),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('补录'));
      await tester.tap(find.text('补录'));
      await tester.pumpAndSettle();
      expect(find.text('录入加油信息'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).at(0), '200');
      await tester.enterText(find.byType(TextFormField).at(1), '25');
      await tester.ensureVisible(find.text('保存'));
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(state.garage.records('fuelLogs', state.vin).single['liters'], 25);
      expect(state.garage.fuelEvents(state.vin), isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
