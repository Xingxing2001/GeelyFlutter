import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingyue_app/main.dart';
import 'package:xingyue_app/models/app_state.dart';
import 'package:xingyue_app/ui/appearance_page.dart';
import 'package:xingyue_app/ui/app_background.dart';
import 'package:xingyue_app/models/appearance_store.dart';
import 'app_test.dart' show TestClient;

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('display settings offers only system light and dark', (
    tester,
  ) async {
    final store = AppearanceStore();
    await tester.pumpWidget(MaterialApp(home: AppearancePage(store: store)));
    expect(find.text('跟随系统'), findsOneWidget);
    expect(find.text('浅色'), findsOneWidget);
    expect(find.text('深色'), findsOneWidget);
    expect(find.textContaining('背景'), findsNothing);
    expect(find.textContaining('相册'), findsNothing);
    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();
    expect(store.mode, ThemeMode.dark);
    final chosen = tester.widget<ListTile>(find.widgetWithText(ListTile, '深色'));
    expect(chosen.selected, true);
    await tester.tap(find.text('跟随系统'));
    await tester.pumpAndSettle();
    expect(store.mode, ThemeMode.system);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('system brightness and override apply across home and login', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(410, 900);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final store = AppearanceStore();
    final client = TestClient()
      ..session = {'account': {}, 'phone': '13800000000'};
    final state = AppState(client, appearance: store)..starting = false;
    await state.reload();
    await tester.pumpWidget(XingyueApp(state: state));
    await tester.pumpAndSettle();
    BuildContext canvasContext() =>
        tester.element(find.byType(AppBackground).first);
    expect(Theme.of(canvasContext()).brightness, Brightness.dark);
    await store.setMode(ThemeMode.light);
    await tester.pumpAndSettle();
    expect(Theme.of(canvasContext()).brightness, Brightness.light);
    await store.setMode(ThemeMode.system);
    await tester.pumpAndSettle();
    expect(Theme.of(canvasContext()).brightness, Brightness.dark);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(Theme.of(canvasContext()).brightness, Brightness.light);
    client.session = {};
    state.notifyListeners();
    await tester.pumpAndSettle();
    expect(Theme.of(canvasContext()).brightness, Brightness.light);
    await store.setMode(ThemeMode.dark);
    await tester.pumpAndSettle();
    expect(Theme.of(canvasContext()).brightness, Brightness.dark);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
