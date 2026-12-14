import 'dart:io';
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:xingyue_app/api/geely_client.dart';
import 'package:xingyue_app/main.dart';
import 'package:xingyue_app/models/app_state.dart';
import 'package:xingyue_app/models/control_command.dart';
import 'package:xingyue_app/ui/control_pages.dart';
import 'package:xingyue_app/ui/control_feedback.dart';
import 'app_test.dart' show review;

Json car(String id) => {
  'vin': id,
  'seriesName': '星越 L · 东方曜',
  'plateNo': id == 'TEST-A' ? '测试车辆 A' : '测试车辆 B',
  'ownerFlag': true,
  'tspHost': 'https://gric-hf-api.geely.com',
  'seriesCode': 'TEST',
  'brandCode': 'GEELY',
  'tenantId': 'GEELY',
  'tspPlatform': 2,
};

class Client extends GeelyClient {
  Client(http.Client transport) : super(transport: transport) {
    config = {
      'vehicleHeaders': <String, String>{},
      'vehicleSecret': 'test',
      'vehicleEncryptKey': '0123456789abcdef',
      'vehicleEncryptIv': 'abcdef0123456789',
    };
    session = {
      'account': {},
      'vehicle': {'accessToken': 'test'},
      'phone': '13800000000',
    };
  }
  @override
  Future<void> refresh() async {}
  @override
  Future<List<Json>> vehicles() async => [car('TEST-A'), car('TEST-B')];
  @override
  Future<Json> status(Json car) async => {
    'runningStatus': {'fuelLevelPct': '65'},
    'basic': {'speed': '0', 'distanceToEmpty': '520'},
    'climateStatus': {'interiorTemp': '26'},
    'additionalMaintenanceStatus': {'odometer': '12680'},
  };
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  tearDown(TopNotice.clear);
  setUpAll(() async {
    if (const bool.fromEnvironment('REVIEW_SHOTS')) {
      final data = ByteData.sublistView(
        await File(
          '/System/Library/Fonts/Supplemental/Arial Unicode.ttf',
        ).readAsBytes(),
      );
      for (final family in ['sans-serif', 'Roboto']) {
        await (FontLoader(family)..addFont(Future.value(data))).load();
      }
      final barlow = FontLoader('Barlow');
      for (final weight in [200, 300, 400, 500, 600]) {
        barlow.addFont(
          Future.value(
            ByteData.sublistView(
              await File('assets/fonts/Barlow-$weight.ttf').readAsBytes(),
            ),
          ),
        );
      }
      await barlow.load();
      final icons = ByteData.sublistView(
        await File(
          '/Users/kyran/Library/Developer/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        ).readAsBytes(),
      );
      await (FontLoader('MaterialIcons')..addFont(Future.value(icons))).load();
    }
  });
  Future<AppState> setup(WidgetTester tester, http.Client transport) async {
    tester.view.physicalSize = const Size(410, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = AppState(Client(transport))..starting = false;
    await state.reload();
    state.capability = {'C_RHL_1': 'Y', 'C_RDU_2_2': 'Y'};
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('review'),
        child: XingyueApp(state: state),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => precacheImage(
        const AssetImage('assets/images/car.png'),
        tester.element(find.byType(AppShell)),
      ),
    );
    await tester.pump();
    state.capability = {'C_RHL_1': 'Y', 'C_RDU_2_2': 'Y'};
    return state;
  }

  testWidgets('vehicle chevron opens chooser and switches selected vehicle', (
    tester,
  ) async {
    final state = await setup(
      tester,
      MockClient((r) async => http.Response('{"code":"0","data":{}}', 200)),
    );
    await review(tester, 'home-0.3.8');
    await tester.tap(find.byTooltip('切换车辆'));
    await tester.pumpAndSettle();
    expect(find.text('切换车辆'), findsOneWidget);
    expect(find.text('测试车辆 B'), findsOneWidget);
    await review(tester, 'vehicle-picker-0.3.8');
    await tester.tap(find.text('测试车辆 B'));
    await tester.pumpAndSettle();
    expect(state.vin, 'TEST-B');
    expect(find.text('切换车辆'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'cancel prevents submission and accepted command stays nonblocking until success',
    (tester) async {
      var posts = 0;
      final state = await setup(
        tester,
        MockClient((r) async {
          if (r.method == 'POST' &&
              r.url.path.endsWith('/remoteControl/control')) {
            posts++;
            return http.Response(
              '{"code":"0","data":{"sessionId":"test"}}',
              200,
            );
          }
          return http.Response('{"code":"0","data":{"status":1}}', 200);
        }),
      );
      final c = tester.element(find.byType(AppShell));
      runControl(c, state, ControlCommand.lock(true));
      await tester.pumpAndSettle();
      expect(find.text('确认锁定车门？'), findsOneWidget);
      await review(tester, 'control-confirm-0.3.8');
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(posts, 0);
      final operation = runControl(c, state, ControlCommand.lock(true));
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.bySemanticsLabel('正在处理车辆操作'), findsNothing);
      expect(find.text('锁定车门指令已下发，等待车辆响应'), findsOneWidget);
      expect(find.text('锁定车门成功'), findsNothing);
      expect(find.text('指令结果'), findsNothing);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await review(tester, 'control-sent-1.1.28');
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 200));
      await operation;
      await tester.pump();
      expect(posts, 1);
      expect(find.text('锁定车门成功'), findsOneWidget);
      expect(find.bySemanticsLabel('正在处理车辆操作'), findsNothing);
      expect(find.text('指令结果'), findsNothing);
      await tester.pump(const Duration(milliseconds: 200));
      await review(tester, 'control-success-1.1.28');
      await state.logout();
      await tester.pumpAndSettle();
      expect(find.text('锁定车门成功'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'duplicate taps show one confirmation and logout dismisses it without sending',
    (tester) async {
      var posts = 0;
      final state = await setup(
        tester,
        MockClient((r) async {
          if (r.method == 'POST' &&
              r.url.path.endsWith('/remoteControl/control')) {
            posts++;
          }
          return http.Response('{}', 200);
        }),
      );
      final c = tester.element(find.byType(AppShell));
      final first = runControl(c, state, ControlCommand.lock(true));
      final second = runControl(c, state, ControlCommand.lock(true));
      await tester.pumpAndSettle();
      expect(find.text('确认锁定车门？'), findsOneWidget);
      await state.logout();
      await tester.pumpAndSettle();
      await first;
      await second;
      expect(find.text('确认锁定车门？'), findsNothing);
      expect(posts, 0);
      expect(state.controlBusy, false);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'result follows navigation and is retained until foreground resume',
    (tester) async {
      final response = Completer<http.Response>();
      var posts = 0;
      final state = await setup(
        tester,
        MockClient((r) async {
          if (r.method == 'POST' &&
              r.url.path.endsWith('/remoteControl/control')) {
            posts++;
            return http.Response(
              '{"code":"0","data":{"sessionId":"pending"}}',
              200,
            );
          }
          if (r.url.path.contains('queryProcessResult')) return response.future;
          return http.Response('{"code":"0","data":{}}', 200);
        }),
      );
      final nav = stateNavigator(state).currentState!;
      nav.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('发起操作页面')),
        ),
      );
      await tester.pumpAndSettle();
      final operation = runControl(
        tester.element(find.text('发起操作页面')),
        state,
        ControlCommand.lock(true),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(state.controlBusy, true);
      expect(find.byType(PopScope<void>), findsNothing);
      expect(find.text('锁定车门成功'), findsNothing);
      nav.pop();
      await tester.pumpAndSettle();
      expect(find.text('发起操作页面'), findsNothing);
      await tester.pump(const Duration(seconds: 3));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      response.complete(http.Response('{"code":"0","data":{"status":1}}', 200));
      await tester.pump();
      await operation;
      await tester.pump(const Duration(seconds: 6));
      expect(find.text('锁定车门成功'), findsNothing);
      expect(state.controlNotice?.message, '锁定车门成功');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('锁定车门成功'), findsOneWidget);
      expect(state.controlNotice, isNull);
      expect(state.controlBusy, false);
      expect(posts, 1);
      await review(tester, 'control-return-success-1.1.28');
      expect(find.text('锁定车门成功'), findsOneWidget);
      expect(state.error, isNull);
      TopNotice.clear();
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'failure notice shows the vehicle reason in dark mode with larger text',
    (tester) async {
      const reason = '车辆暂时不满足执行条件，请确认车门已关闭、车辆已驻车后再试。';
      final state = await setup(
        tester,
        MockClient(
          (r) async => http.Response(
            r.method == 'POST' && r.url.path.endsWith('/remoteControl/control')
                ? '{"code":"0","data":{"sessionId":"failed"}}'
                : '{"code":"0","data":{"status":2,"description":"$reason"}}',
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );
      await state.appearance.setMode(ThemeMode.dark);
      tester.platformDispatcher.textScaleFactorTestValue = 1.35;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      final operation = runControl(
        tester.element(find.byType(AppShell)),
        state,
        ControlCommand.lock(true),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 3));
      await operation;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('锁定车门失败：$reason'), findsOneWidget);
      expect(find.text('锁定车门成功'), findsNothing);
      expect(tester.takeException(), isNull);
      await review(tester, 'control-failure-dark-large-1.1.28');
      expect(find.text('锁定车门失败：$reason'), findsOneWidget);
      TopNotice.clear();
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('unconfirmed outcome is never presented as success or failure', (
    tester,
  ) async {
    final state = await setup(
      tester,
      MockClient((r) async {
        if (r.method == 'POST') {
          return http.Response('{"code":"0","data":{}}', 200);
        }
        throw Exception('offline');
      }),
    );
    final op = runControl(
      tester.element(find.byType(AppShell)),
      state,
      ControlCommand.lock(true),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await op;
    await tester.pump();
    expect(find.text('锁定车门结果暂未确认，请刷新车况'), findsOneWidget);
    expect(find.text('锁定车门成功'), findsNothing);
    expect(state.controlBusy, false);
    TopNotice.clear();
    await tester.pumpWidget(const SizedBox());
  });
}
