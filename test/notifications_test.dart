import 'dart:async';
import 'dart:io';
import 'dart:ui' show SemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xingyue_app/api/geely_client.dart';
import 'package:xingyue_app/models/app_state.dart';
import 'package:xingyue_app/models/garage_store.dart';
import 'package:xingyue_app/models/notification_entry.dart';
import 'package:xingyue_app/ui/design.dart';
import 'package:xingyue_app/ui/notifications_page.dart';
import 'package:xingyue_app/ui/feedback.dart';
import 'app_test.dart' show TestClient, review;

class NotificationClient extends GeelyClient {
  NotificationClient({super.storage});
  @override
  Future<void> refresh() async {}
  @override
  Future<List<Json>> vehicles() => TestClient().vehicles();
  @override
  Future<Json> status(Json car) => TestClient().status(car);
  bool fail = false;
  Completer<Json>? delayed;
  bool paginated = false, failSecond = false;
  final List<int> messagePages = [];
  @override
  Future<Json> vehicle(
    String method,
    String path, {
    Json? car,
    Json? payload,
    Map<String, String>? extraHeaders,
  }) async {
    if (!path.contains('/car/message/list')) return {'code': 0, 'data': []};
    final page = payload?['pageNum'] as int? ?? 1;
    messagePages.add(page);
    if (paginated) {
      if (page == 2 && failSecond) throw const GeelyException('offline');
      return {
        'code': 0,
        'data': [
          for (var i = 0; i < (page == 1 ? 20 : 1); i++)
            {
              'id': 'page-$page-$i',
              'title': '远端消息 $page-$i',
              'createTime': DateTime.now()
                  .subtract(Duration(minutes: i))
                  .toIso8601String(),
            },
        ],
      };
    }
    if (car?['vin'] == 'OTHER') {
      return {
        'code': 0,
        'data': [
          {'id': 'new', 'title': '新车消息'},
        ],
      };
    }
    if (delayed != null) return delayed!.future;
    if (fail) throw const GeelyException('offline');
    return {
      'code': 0,
      'data': [
        {
          'id': 'official-1',
          'title': '车辆消息',
          'content': '车辆服务消息正文',
          'createTime': DateTime.now()
              .subtract(const Duration(days: 1))
              .toIso8601String(),
        },
      ],
    };
  }
}

class FailingReadStorage extends FlutterSecureStorage {
  @override
  Future<void> write({
    required String key,
    required String? value,
    AndroidOptions? aOptions,
    AppleOptions? iOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => throw StateError('disk full');
}

class QueuedReadStorage extends FlutterSecureStorage {
  final gate = Completer<void>();
  int writes = 0;
  @override
  Future<void> write({
    required String key,
    required String? value,
    AndroidOptions? aOptions,
    AppleOptions? iOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (++writes == 1) {
      await gate.future;
      throw StateError('first write failed');
    }
    await super.write(
      key: key,
      value: value,
      aOptions: aOptions,
      iOptions: iOptions,
      lOptions: lOptions,
      webOptions: webOptions,
      mOptions: mOptions,
      wOptions: wOptions,
    );
  }
}

class DelayedReadStorage extends FlutterSecureStorage {
  Completer<void>? gate;
  @override
  Future<void> write({
    required String key,
    required String? value,
    AndroidOptions? aOptions,
    AppleOptions? iOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    await gate?.future;
    await super.write(
      key: key,
      value: value,
      aOptions: aOptions,
      iOptions: iOptions,
      lOptions: lOptions,
      webOptions: webOptions,
      mOptions: mOptions,
      wOptions: wOptions,
    );
  }
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  tearDown(TopNotice.clear);
  setUpAll(() async {
    if (!const bool.fromEnvironment('REVIEW_SHOTS')) return;
    final chinese = ByteData.sublistView(
      await File(
        '/System/Library/Fonts/Supplemental/Arial Unicode.ttf',
      ).readAsBytes(),
    );
    for (final family in ['sans-serif', 'Roboto']) {
      await (FontLoader(family)..addFont(Future.value(chinese))).load();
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

  test(
    'read revisions persist per vehicle/account, and completed commands become unread again',
    () async {
      final store = GarageStore(const FlutterSecureStorage());
      await store.open('owner');
      final pending = NotificationEntry.command({
        'id': 'job',
        'title': '锁定车门',
        'stage': '等待车辆响应',
      });
      final success = NotificationEntry.command({
        'id': 'job',
        'title': '锁定车门',
        'stage': '执行成功',
      });
      expect(pending.status, '已下发');
      expect(pending.outcome, NotificationOutcome.pending);
      await store.markNotificationsRead('A', {pending.id: pending.revision});
      expect(store.notificationRead('A', pending.id, pending.revision), true);
      expect(store.notificationRead('A', success.id, success.revision), false);
      expect(store.notificationRead('B', pending.id, pending.revision), false);
      final restored = GarageStore(const FlutterSecureStorage());
      await restored.open('owner');
      expect(
        restored.notificationRead('A', pending.id, pending.revision),
        true,
      );
      await restored.open('other-owner');
      expect(
        restored.notificationRead('A', pending.id, pending.revision),
        false,
      );
      expect(
        NotificationEntry.command({'stage': '结果待确认'}).outcome,
        NotificationOutcome.unknown,
      );
      expect(notificationTime('not-a-time'), isNull);
      expect(notificationTime(1797200000), notificationTime(1797200000000));
    },
  );

  test('failed persistence rolls back optimistic read state', () async {
    final store = GarageStore(FailingReadStorage());
    await store.open('owner');
    await expectLater(
      store.markNotificationsRead('A', {'one': 'revision'}),
      throwsStateError,
    );
    expect(store.notificationRead('A', 'one', 'revision'), false);
  });
  test(
    'concurrent read marks are queued and a failed write cannot taint a later success',
    () async {
      final storage = QueuedReadStorage();
      final store = GarageStore(storage);
      await store.open('owner');
      final first = store.markNotificationsRead('A', {'first': 'v1'});
      final failure = expectLater(first, throwsStateError);
      final second = store.markNotificationsRead('A', {'second': 'v2'});
      await Future<void>.delayed(Duration.zero);
      expect(storage.writes, 1);
      storage.gate.complete();
      await failure;
      await second;
      expect(store.notificationRead('A', 'first', 'v1'), false);
      expect(store.notificationRead('A', 'second', 'v2'), true);
      final restored = GarageStore(const FlutterSecureStorage());
      await restored.open('owner');
      expect(restored.notificationRead('A', 'first', 'v1'), false);
      expect(restored.notificationRead('A', 'second', 'v2'), true);
    },
  );

  Future<AppState> setup(
    WidgetTester tester, {
    NotificationClient? client,
    double width = 390,
    double scale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final state = AppState(
      (client ?? NotificationClient())
        ..session = {'account': {}, 'phone': '13800000000'},
    )..starting = false;
    await state.garage.open('owner');
    await state.reload();
    final time = DateTime.now();
    state.garage.data['commands'] = [
      {
        'id': 'failed',
        'vin': 'TEST',
        'title': '开启空调',
        'stage': '执行失败',
        'detail': '请本地启动车辆后重试',
        'descriptionCode': '2048',
        'time': time.toIso8601String(),
      },
      {
        'id': 'lock',
        'vin': 'TEST',
        'title': '锁定车门',
        'stage': '执行成功',
        'detail': '车辆已确认，全部车门已上锁',
        'time': time.subtract(const Duration(minutes: 6)).toIso8601String(),
      },
      {
        'id': 'pending',
        'vin': 'TEST',
        'title': '闪灯寻车',
        'stage': '等待车辆响应',
        'time': time.subtract(const Duration(minutes: 8)).toIso8601String(),
      },
    ];
    state.garage.data['notices'] = [
      {
        'id': 'maintenance',
        'vin': 'TEST',
        'title': '保养提醒',
        'content': '保养剩余里程已达到设置的提醒条件。',
        'time': time.subtract(const Duration(hours: 1)).toIso8601String(),
      },
    ];
    state.garage.data['fenceEvents'] = [
      {
        'id': 'fence',
        'vin': 'TEST',
        'event': '进入',
        'name': '家',
        'time': time.subtract(const Duration(days: 1)).toIso8601String(),
      },
    ];
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('review'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appTheme(brightness),
          home: NotificationsPage(state: state),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return state;
  }

  for (final brightness in Brightness.values) {
    for (final size in [(390.0, 1.0), (320.0, 1.35)]) {
      testWidgets('aligned notification list and details $brightness $size', (
        tester,
      ) async {
        final state = await setup(
          tester,
          width: size.$1,
          scale: size.$2,
          brightness: brightness,
        );
        expect(find.text('执行失败'), findsOneWidget);
        final title = tester.getRect(
          find.byKey(const ValueKey('title-command:failed')),
        );
        final status = tester.getRect(
          find.byKey(const ValueKey('status-command:failed')),
        );
        expect(status.left, greaterThan(title.left));
        expect(
          (status.top - title.top).abs(),
          lessThan(9),
          reason: 'Status belongs on the title line',
        );
        expect(find.text('已下发'), findsOneWidget);
        await review(
          tester,
          'notifications-${brightness.name}-${size.$1.toInt()}',
        );
        await tester.tap(find.byKey(const ValueKey('title-command:failed')));
        await tester.pumpAndSettle();
        expect(find.text('结果码 2048'), findsOneWidget);
        final entry = NotificationEntry.command(
          state.garage.records('commands', 'TEST').first,
        );
        expect(
          state.garage.notificationRead('TEST', entry.id, entry.revision),
          true,
        );
        await review(
          tester,
          'notifications-detail-${brightness.name}-${size.$1.toInt()}',
        );
        await tester.tap(find.text('车辆提醒').first);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('title-command:failed')),
          findsNothing,
        );
        expect(find.textContaining('保养提醒'), findsOneWidget);
        await tester.tap(find.text('全部已读'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 2));
        expect(find.text('全部已读'), findsNWidgets(2));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  testWidgets(
    'remote failures retain local records and late responses cannot cross vehicles',
    (tester) async {
      final client = NotificationClient()..fail = true;
      final state = await setup(tester, client: client);
      expect(
        find.byKey(const ValueKey('title-command:failed')),
        findsOneWidget,
      );
      expect(find.textContaining('同步失败'), findsOneWidget);
      client.fail = false;
      client.delayed = Completer<Json>();
      await tester.tap(find.text('重试'));
      await tester.pump();
      state.selected = {...state.selected!, 'vin': 'OTHER'};
      state.notifyListeners();
      await tester.pump();
      client.delayed!.complete({
        'code': 0,
        'data': [
          {'id': 'stale', 'title': '旧车消息'},
        ],
      });
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('title-command:failed')), findsNothing);
      expect(find.textContaining('旧车消息'), findsNothing);
      expect(find.textContaining('新车消息'), findsOneWidget);
      state.client.expire();
      await tester.pumpAndSettle();
      expect(find.text('旧车消息'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('reader tap expands a message and marks it read', (tester) async {
    final handle = tester.ensureSemantics();
    try {
      final state = await setup(tester);
      final node = tester.getSemantics(
        find.byKey(const ValueKey('title-command:failed')),
      );
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), true);
      node.owner!.performAction(node.id, SemanticsAction.tap);
      await tester.pumpAndSettle();
      expect(find.text('结果码 2048'), findsOneWidget);
      final row = NotificationEntry.command(
        state.garage.records('commands', 'TEST').first,
      );
      expect(state.garage.notificationRead('TEST', row.id, row.revision), true);
      await tester.pumpWidget(const SizedBox());
    } finally {
      handle.dispose();
    }
  });
  testWidgets(
    'returning to a vehicle cannot let an older write reset the next operation counter',
    (tester) async {
      final storage = DelayedReadStorage();
      final state = await setup(
        tester,
        client: NotificationClient(storage: storage),
      );
      storage.gate = Completer<void>();
      await tester.tap(find.byKey(const ValueKey('title-command:failed')));
      await tester.pumpAndSettle();
      final car = state.selected!;
      state.selected = {...car, 'vin': 'OTHER'};
      state.notifyListeners();
      await tester.pumpAndSettle();
      state.selected = car;
      state.notifyListeners();
      await tester.pumpAndSettle();
      storage.gate!.complete();
      await tester.pumpAndSettle();
      storage.gate = Completer<void>();
      await tester.tap(find.byKey(const ValueKey('title-command:lock')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, '全部已读'))
            .onPressed,
        isNull,
      );
      storage.gate!.complete();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, '全部已读'))
            .onPressed,
        isNotNull,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'pagination keeps first-page messages on failure and retries without duplicates',
    (tester) async {
      final client = NotificationClient()
        ..paginated = true
        ..failSecond = true;
      await setup(tester, client: client);
      final list = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('加载更多车辆消息'),
        400,
        scrollable: list,
      );
      await tester.tap(find.text('加载更多车辆消息'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('同步失败'),
        -600,
        scrollable: list,
      );
      expect(find.textContaining('同步失败'), findsOneWidget);
      expect(client.messagePages, [1, 2]);
      client.failSecond = false;
      await tester.scrollUntilVisible(
        find.text('加载更多车辆消息'),
        600,
        scrollable: list,
      );
      await tester.tap(find.text('加载更多车辆消息'));
      await tester.pumpAndSettle();
      expect(client.messagePages, [1, 2, 2]);
      expect(find.text('加载更多车辆消息'), findsNothing);
      await tester.scrollUntilVisible(
        find.textContaining('远端消息 2-0'),
        -400,
        scrollable: list,
      );
      expect(find.textContaining('远端消息 2-0'), findsOneWidget);
      expect(find.textContaining('远端消息 1-0'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
