import 'dart:async';
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:xingyue_app/api/geely_client.dart';
import 'package:xingyue_app/models/app_state.dart';
import 'package:xingyue_app/models/garage_store.dart';
import 'package:xingyue_app/main.dart';
import 'package:xingyue_app/ui/components.dart';
import 'package:xingyue_app/ui/login_page.dart';
import 'app_test.dart' show TestClient;

class SlowClient extends TestClient {
  Completer<List<Json>>? pending;
  @override
  Future<List<Json>> vehicles() => pending?.future ?? super.vehicles();
}

class DelayedDeleteStorage extends FlutterSecureStorage {
  final gate = Completer<void>();
  bool delay = true;
  @override
  Future<void> delete({
    required String key,
    AndroidOptions? aOptions,
    AppleOptions? iOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (delay) {
      delay = false;
      await gate.future;
    }
    await super.delete(key: key);
  }
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  testWidgets(
    'expired feature removes detail route and back cannot reveal data',
    (tester) async {
      final client = TestClient()
        ..session = {'account': {}, 'phone': '13800000000'};
      final state = AppState(client)..starting = false;
      await state.reload();
      await tester.pumpWidget(XingyueApp(state: state));
      await tester.pumpAndSettle();
      stateNavigator(state).currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) =>
              const AppPage(title: '敏感车辆详情', child: Text('旧账号行程轨迹')),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        () => client.check({'code': '40101'}),
        throwsA(isA<GeelyException>()),
      );
      expect(state.selected, isNull);
      expect(state.status, isEmpty);
      expect(state.cars, isEmpty);
      expect(state.garage.accountKey, isNull);
      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.text('旧账号行程轨迹'), findsNothing);
      expect(find.text('登录已过期，请重新登录'), findsOneWidget);
      expect(stateNavigator(state).currentState!.canPop(), false);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );
  test(
    'late successful vehicle response cannot refill data after logout',
    () async {
      final client = SlowClient()
        ..session = {'account': {}, 'phone': '13800000000'};
      final state = AppState(client)..starting = false;
      final gate = Completer<List<Json>>();
      client.pending = gate;
      final request = state.reload();
      await Future<void>.delayed(Duration.zero);
      await state.logout();
      gate.complete([
        {'vin': 'OLD'},
      ]);
      await request;
      expect(state.loggedIn, false);
      expect(state.cars, isEmpty);
      expect(state.status, isEmpty);
      expect(state.selected, isNull);
    },
  );
  test('late expired response cannot log out a newer account', () async {
    final gate = Completer<http.Response>();
    final client = GeelyClient(transport: MockClient((_) => gate.future))
      ..session = {'account': {}, 'phone': 'old'};
    final state = AppState(client)..starting = false;
    final pending = client.send(
      'GET',
      Uri.parse('https://example.test/read'),
      {},
      null,
    );
    await Future<void>.delayed(Duration.zero);
    await state.logout();
    client.session = {'account': {}, 'phone': 'new'};
    gate.complete(http.Response(jsonEncode({'code': '401'}), 401));
    await expectLater(pending, throwsA(isA<GeelyException>()));
    expect(client.phone, 'new');
    expect(client.loggedIn, true);
  });
  test(
    'late mocked expired response cannot expire a newer AppState epoch',
    () async {
      final client = SlowClient()..session = {'account': {}, 'phone': 'old'};
      final state = AppState(client)..starting = false;
      final gate = Completer<List<Json>>();
      client.pending = gate;
      final pending = state.reload();
      await Future<void>.delayed(Duration.zero);
      await state.logout();
      client.session = {'account': {}, 'phone': 'new'};
      gate.completeError(const GeelyException('expired', expired: true));
      await pending;
      expect(state.loggedIn, true);
      expect(client.phone, 'new');
    },
  );
  test(
    'delayed session deletion is ordered before saving a new login',
    () async {
      final storage = DelayedDeleteStorage();
      final client = GeelyClient(storage: storage)
        ..session = {'account': {}, 'phone': 'old'};
      final leaving = client.logout();
      await Future<void>.delayed(Duration.zero);
      client.session = {'account': {}, 'phone': 'new'};
      final saving = client.save();
      storage.gate.complete();
      await leaving;
      await saving;
      expect(jsonDecode((await storage.read(key: 'session'))!)['phone'], 'new');
    },
  );
  test(
    'garage reopening waits for pending logout deletion and cannot restore old cache',
    () async {
      final storage = DelayedDeleteStorage();
      final store = GarageStore(storage);
      await store.open('same-account');
      store.data = {
        'snapshot': {'old': true},
      };
      await store.save();
      final clearing = store.clear();
      final reopening = store.open('same-account');
      storage.gate.complete();
      await clearing;
      await reopening;
      expect(store.accountKey, isNotNull);
      expect(store.data, isEmpty);
    },
  );
}
