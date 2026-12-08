import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingyue_app/api/geely_client.dart';
import 'package:xingyue_app/main.dart';
import 'package:xingyue_app/models/app_state.dart';
import 'package:xingyue_app/models/control_command.dart';
import 'package:xingyue_app/models/garage_store.dart';
import 'package:xingyue_app/services/control_service.dart';
import 'package:xingyue_app/ui/car_studio_page.dart';
import 'package:xingyue_app/ui/car_view.dart';
import 'package:xingyue_app/ui/home_page.dart';
import 'package:xingyue_app/ui/lock_slider.dart';
import 'app_test.dart' show TestClient, review;

class CountClient extends TestClient {
  int commands = 0;
  @override
  Future<Json> vehicle(
    String method,
    String path, {
    Json? car,
    Json? payload,
    Map<String, String>? extraHeaders,
  }) async {
    if (path.contains('/remoteControl/control')) {
      commands++;
      return {
        'code': 0,
        'data': {'sessionId': 'test'},
      };
    }
    if (path.contains('queryProcessResult')) {
      return {
        'code': 0,
        'data': {'status': 3},
      };
    }
    return {'code': 0, 'data': <String, dynamic>{}};
  }
}

class DelayedCommandStore extends GarageStore {
  final gate = Completer<void>();
  bool first = true;
  DelayedCommandStore() : super(const FlutterSecureStorage());
  @override
  Future<Json> upsert(String bucket, String vin, Json record) async {
    if (first) {
      first = false;
      await gate.future;
    }
    return super.upsert(bucket, vin, record);
  }
}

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
  for (final size in [
    const Size(360, 640),
    const Size(390, 844),
    const Size(430, 932),
  ]) {
    for (final scale in [1.0, 1.35]) {
      testWidgets(
        'all home controls visible without scrolling $size scale $scale',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final state = AppState(
            TestClient()..session = {'account': {}, 'phone': '13800000000'},
          )..starting = false;
          await state.reload();
          await tester.pumpWidget(XingyueApp(state: state));
          await tester.pumpAndSettle();
          expect(
            find.descendant(
              of: find.byType(HomePage),
              matching: find.byType(SingleChildScrollView),
            ),
            findsNothing,
          );
          final nav = tester.getRect(find.bySemanticsLabel('爱车'));
          for (final label in [
            '关闭车窗',
            '一键强冷',
            '车辆健康',
            '闪灯寻车',
            '更多，全部车控',
            '空调，车内 26°',
          ]) {
            final rect = tester.getRect(find.bySemanticsLabel(label));
            expect(rect.bottom, lessThanOrEqualTo(nav.top + 1), reason: label);
            expect(rect.top, greaterThanOrEqualTo(0));
          }
          expect(find.bySemanticsLabel('平均油耗 7.5 L/100km'), findsOneWidget);
          expect(
            tester.getRect(find.byType(LockSlider)).bottom,
            lessThanOrEqualTo(nav.top + 1),
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }
  testWidgets('driving disables commands, and unlock badge is real telemetry', (
    tester,
  ) async {
    final client = CountClient()
      ..session = {'account': {}, 'phone': '13800000000'};
    final state = AppState(client)..starting = false;
    await state.reload();
    state.status['basic']['speed'] = '30';
    state.status['drivingSafetyStatus'] = {'doorLockStatusDriver': '0'};
    await tester.pumpWidget(XingyueApp(state: state));
    await tester.pumpAndSettle();
    expect(find.text('行驶中'), findsOneWidget);
    expect(find.bySemanticsLabel('车门已解锁'), findsOneWidget);
    final quick = tester.widget<Semantics>(find.bySemanticsLabel('关闭车窗'));
    expect(quick.properties.enabled, false);
    await tester.tap(find.bySemanticsLabel('关闭车窗'));
    await tester.pumpAndSettle();
    expect(client.commands, 0);
    await tester.pumpWidget(const SizedBox());
  });
  test(
    'appearance persists per VIN and actual new report takes precedence',
    () async {
      final state = AppState(
        TestClient()..session = {'account': {}, 'phone': '13800000000'},
      )..starting = false;
      await state.garage.open('test');
      await state.reload();
      state.status['updateTime'] = 1;
      state.status['climateStatus']['winPosDriver'] = '0';
      await state.setCarAppearance({
        'paint': 0xff123456,
        'frontWindow': 1.0,
        'reportAt': state.carReportKey,
      });
      expect(CarLook.of(state).frontWindow, 1);
      final restored = AppState(
        TestClient()..session = {'account': {}, 'phone': '13800000000'},
      )..starting = false;
      await restored.garage.open('test');
      restored.selected = state.selected;
      restored.status = Map.from(state.status);
      expect(CarLook.of(restored).frontWindow, 1);
      restored.status['updateTime'] = 2;
      expect(CarLook.of(restored).frontWindow, 0);
      expect(CarLook.of(restored).paint, const Color(0xff123456));
      restored.selected = {'vin': 'OTHER'};
      expect(CarLook.of(restored).paint, isNull);
    },
  );
  testWidgets(
    'studio window and colour sync without overriding a newer report',
    (tester) async {
      final state = AppState(
        TestClient()..session = {'account': {}, 'phone': '13800000000'},
      )..starting = false;
      await state.garage.open('test');
      await state.reload();
      state.status['updateTime'] = 1;
      state.status['climateStatus']['winPosDriver'] = '0';
      await tester.pumpWidget(MaterialApp(home: CarStudioPage(state: state)));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('车窗'));
      await tester.pumpAndSettle();
      expect(CarLook.of(state).frontWindow, 1);
      state.status['updateTime'] = 2;
      state.status['climateStatus']['winPosDriver'] = '0';
      await tester.ensureVisible(find.bySemanticsLabel('莫高蓝'));
      await tester.tap(find.bySemanticsLabel('莫高蓝'));
      await tester.pumpAndSettle();
      expect(CarLook.of(state).frontWindow, 0);
      expect(CarLook.of(state).paint, carPaints['莫高蓝']);
      await tester.ensureVisible(find.text('跟随车辆状态'));
      await tester.tap(find.text('跟随车辆状态'));
      await tester.pumpAndSettle();
      expect(state.carAppearance, isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );
  test('movement while command record is saving prevents submission', () async {
    final client = CountClient()..session = {'account': {}};
    final store = DelayedCommandStore();
    var parked = true;
    final job = CommandJob(
      client: client,
      store: store,
      car: {'vin': 'TEST'},
      command: ControlCommand.lock(false),
      canSubmit: () => parked,
      pollDelay: Duration.zero,
    );
    final pending = job.start();
    await Future<void>.delayed(Duration.zero);
    parked = false;
    store.gate.complete();
    await pending;
    expect(client.commands, 0);
    expect(job.stage, '已取消');
    job.dispose();
  });
  testWidgets(
    'first report change before studio input refreshes its local windows',
    (tester) async {
      final state = AppState(
        TestClient()..session = {'account': {}, 'phone': '13800000000'},
      )..starting = false;
      await state.garage.open('test');
      await state.reload();
      state.status['updateTime'] = 1;
      state.status['climateStatus']['winPosDriver'] = '0';
      await tester.pumpWidget(MaterialApp(home: CarStudioPage(state: state)));
      await tester.pumpAndSettle();
      state.status['updateTime'] = 2;
      state.status['climateStatus']['winPosDriver'] = '100';
      state.notifyListeners();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.bySemanticsLabel('莫高蓝'));
      await tester.tap(find.bySemanticsLabel('莫高蓝'));
      await tester.pumpAndSettle();
      expect(CarLook.of(state).frontWindow, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('actual status and appearance preview visual states', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = AppState(
      TestClient()..session = {'account': {}, 'phone': '13800000000'},
    )..starting = false;
    await state.garage.open('test');
    await state.reload();
    state.status['drivingSafetyStatus'] = {'doorLockStatusDriver': '0'};
    state.status['basic']['speed'] = '30';
    state.status['updateTime'] = 1;
    await state.appearance.setMode(ThemeMode.dark);
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('review'),
        child: XingyueApp(state: state),
      ),
    );
    await tester.pumpAndSettle();
    await review(tester, 'home-driving-dark-0.8.2');
    expect(find.bySemanticsLabel('车门已解锁'), findsOneWidget);
    expect(find.text('行驶中'), findsOneWidget);
    state.status['basic']['speed'] = '0';
    state.notifyListeners();
    await tester.pumpAndSettle();
    await review(tester, 'home-unlocked-dark-0.8.2');
    await state.appearance.setMode(ThemeMode.light);
    await tester.pumpAndSettle();
    await state.setCarAppearance({
      'frontWindow': 1.0,
      'rearWindow': 1.0,
      'reportAt': state.carReportKey,
    });
    await tester.pumpAndSettle();
    await review(tester, 'home-window-preview-0.8.2');
    expect(find.text('外观预览'), findsOneWidget);
    expect(CarLook.of(state).frontWindow, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'both lock states have a door badge and the sole control is the bottom slider',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = AppState(
        TestClient()..session = {'account': {}, 'phone': '13800000000'},
      )..starting = false;
      await state.reload();
      state.status['drivingSafetyStatus'] = {
        for (final k in [
          'doorLockStatusDriver',
          'doorLockStatusDriverRear',
          'doorLockStatusPassenger',
          'doorLockStatusPassengerRear',
        ])
          k: '1',
      };
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('review'),
          child: XingyueApp(state: state),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('车门已锁定'), findsOneWidget);
      expect(find.byType(LockSlider), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^解锁，')), findsNothing);
      expect(find.bySemanticsLabel(RegExp('^锁车，')), findsNothing);
      final slider = tester.getRect(find.byType(LockSlider)),
          actions = tester.getRect(find.bySemanticsLabel('更多，全部车控'));
      expect(slider.top, greaterThan(actions.bottom));
      await review(tester, 'home-locked-light-0.8.2');
      await state.appearance.setMode(ThemeMode.dark);
      await tester.pumpAndSettle();
      await review(tester, 'home-locked-dark-0.8.2');
      state.status['drivingSafetyStatus']['doorLockStatusDriver'] = '0';
      state.notifyListeners();
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('车门已解锁'), findsOneWidget);
      state.status['drivingSafetyStatus'] = {};
      state.notifyListeners();
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('车锁状态待同步'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'accessible slider action opens confirmation and cancel sends nothing',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final client = CountClient()
        ..session = {'account': {}, 'phone': '13800000000'};
      final state = AppState(client)..starting = false;
      await state.garage.open('test');
      await state.reload();
      await tester.pumpWidget(XingyueApp(state: state));
      await tester.pumpAndSettle();
      state.selected = {...state.selected!, 'ownerFlag': true};
      state.capability = {
        for (final code in ControlCommand.lock(false).capabilities) code: 'Y',
      };
      state.status['basic']['speed'] = '0';
      state.notifyListeners();
      await tester.pumpAndSettle();
      final semantics = tester.widget<Semantics>(find.bySemanticsLabel('车锁控制'));
      final action = semantics.properties.customSemanticsActions!.entries
          .firstWhere((e) => e.key.label == '解锁');
      action.value();
      await tester.pumpAndSettle();
      expect(find.text('确认解锁车门？'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(client.commands, 0);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
