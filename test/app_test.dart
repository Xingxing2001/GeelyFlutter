import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:xingyue_app/api/geely_client.dart';
import 'package:xingyue_app/models/app_state.dart';
import 'package:xingyue_app/main.dart';
import 'package:xingyue_app/ui/login_page.dart';
import 'package:xingyue_app/ui/profile_page.dart';

// Test-only API fixture. The shipped app has no fixture or preview entry point.
class TestClient extends GeelyClient {
  @override
  Future<void> refresh() async {}
  @override
  Future<List<Json>> vehicles() async => [
    {
      'vin': 'TEST',
      'seriesName': '星越 L · 东方曜',
      'plateNo': '测试车辆',
      'tspHost': 'https://gric-hf-api.geely.com',
    },
  ];
  @override
  Future<Json> status(Json car) async => {
    'runningStatus': {'fuelLevelPct': '65', 'aveFuelConsumption': '7.5'},
    'basic': {'distanceToEmpty': '520'},
    'climateStatus': {'interiorTemp': '26'},
    'additionalMaintenanceStatus': {'odometer': '12680'},
  };
}

Future<void> review(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('REVIEW_SHOTS')) {
    return;
  }
  await tester.runAsync(() async {
    final context = tester.element(find.byKey(const ValueKey('review')));
    for (final asset in [
      'assets/images/car.png',
      'assets/images/car/body.png',
      'assets/images/car/cabin.png',
      'assets/images/car/glass.png',
      'assets/images/car/paint.png',
      'assets/images/car/shadow.png',
      'assets/images/login-sky.png',
      'assets/images/mountain-lake.png',
    ]) {
      await precacheImage(AssetImage(asset), context);
    }
  });
  await tester.pump();
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('review')),
    );
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory('build/review').create(recursive: true);
    await File(
      'build/review/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  test(
    'numeric readings format official decimals without hiding valid mileage',
    () {
      final state = AppState(TestClient())
        ..status = {
          'additionalMaintenanceStatus': {'odometer': '18828.000'},
          'climateStatus': {'interiorTemp': '24.100'},
          'basic': {'distanceToEmpty': '255.0'},
          'runningStatus': {'fuelLevelPct': '255.0'},
        };
      expect(state.value('additionalMaintenanceStatus', 'odometer'), '18,828');
      expect(state.value('climateStatus', 'interiorTemp'), '24.1');
      expect(state.value('basic', 'distanceToEmpty'), '255');
      expect(state.value('runningStatus', 'fuelLevelPct'), '—');
    },
  );

  test(
    'lock display requires complete locked reports and preserves unknown states',
    () {
      final state = AppState(TestClient());
      expect(state.locked, isNull);
      state.status = {
        'drivingSafetyStatus': {'doorLockStatusDriver': '1'},
      };
      expect(state.locked, isNull);
      state.status = {
        'drivingSafetyStatus': {
          'doorLockStatusDriver': '1',
          'doorLockStatusDriverRear': '1',
          'doorLockStatusPassenger': '1',
          'doorLockStatusPassengerRear': '1',
        },
      };
      expect(state.locked, isTrue);
      state.status['drivingSafetyStatus']['doorLockStatusPassenger'] = '0';
      expect(state.locked, isFalse);
    },
  );

  setUpAll(() async {
    if (const bool.fromEnvironment('REVIEW_SHOTS')) {
      final data = ByteData.sublistView(
        await File(
          '/System/Library/Fonts/Supplemental/Arial Unicode.ttf',
        ).readAsBytes(),
      );
      final icons = ByteData.sublistView(
        await File(
          '/Users/kyran/Library/Developer/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        ).readAsBytes(),
      );
      await (FontLoader('MaterialIcons')..addFont(Future.value(icons))).load();
      for (final family in ['sans-serif', 'Roboto']) {
        await (FontLoader(family)..addFont(Future.value(data))).load();
      }
    }
  });
  testWidgets('logged out user sees SMS login with no demo entry', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(410, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = AppState(TestClient())..starting = false;
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('review'),
        child: XingyueApp(state: state),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => precacheImage(
        const AssetImage('assets/images/login-sky.png'),
        tester.element(find.byType(LoginPage)),
      ),
    );
    await tester.pump();
    await review(tester, 'login');
    if (const bool.fromEnvironment('REVIEW_SHOTS')) {
      await state.appearance.setMode(ThemeMode.dark);
      await tester.pumpAndSettle();
      await review(tester, 'login-dark-0.4.1');
      await state.appearance.setMode(ThemeMode.light);
      await tester.pumpAndSettle();
      await review(tester, 'login-light-0.4.1');
    }
    expect(find.bySemanticsLabel('验证码登录'), findsOneWidget);
    expect(find.text('获取验证码'), findsOneWidget);
    expect(find.textContaining('演示'), findsNothing);
    await tester.tap(find.text('获取验证码'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('请输入正确的 11 位手机号'));
    expect(find.text('请输入正确的 11 位手机号'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('official response renders home and expanded navigation works', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(410, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final client = TestClient()
      ..session = {
        'account': {'token': 'test'},
        'phone': '13800000000',
      };
    final state = AppState(client)..starting = false;
    await state.reload();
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
    await review(tester, 'home');
    if (const bool.fromEnvironment('REVIEW_SHOTS')) {
      await state.appearance.setMode(ThemeMode.dark);
      await tester.pumpAndSettle();
      await review(tester, 'home-dark-0.8.2');
      await state.appearance.setMode(ThemeMode.light);
      await tester.pumpAndSettle();
      await review(tester, 'home-light-0.8.2');
    }
    expect(find.bySemanticsLabel('续航 520 公里'), findsOneWidget);
    expect(find.bySemanticsLabel('油量 65%'), findsOneWidget);
    expect(find.bySemanticsLabel('总里程 12,680 km'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.bySemanticsLabel('地图'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('续航 520 公里'), findsNothing);
    expect(find.text('导航过去'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('我的'));
    await tester.pumpAndSettle();
    await review(tester, 'profile');
    if (const bool.fromEnvironment('REVIEW_SHOTS')) {
      await state.appearance.setMode(ThemeMode.dark);
      await tester.pumpAndSettle();
      await review(tester, 'profile-dark-0.8.2');
      await state.appearance.setMode(ThemeMode.light);
      await tester.pumpAndSettle();
      await review(tester, 'profile-light-0.8.2');
    }
    expect(find.text('已连接吉利账号'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('退出登录'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(ProfilePage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('退出登录'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
