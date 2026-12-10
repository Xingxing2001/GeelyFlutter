import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:xingyue_app/main.dart';
import 'package:xingyue_app/models/app_state.dart';
import 'package:xingyue_app/ui/design.dart';
import 'package:xingyue_app/ui/car_view.dart';
import 'app_test.dart' show TestClient;

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  testWidgets(
    'system theme changes live and explicit selection takes priority',
    (tester) async {
      final state = AppState(TestClient());
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpWidget(XingyueApp(state: state));
      await tester.pumpAndSettle();
      Brightness current() =>
          Theme.of(tester.element(find.byType(BrandLogo))).brightness;
      expect(current(), Brightness.light);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(current(), Brightness.dark);
      await state.appearance.setMode(ThemeMode.light);
      await tester.pumpAndSettle();
      expect(current(), Brightness.light);
      await state.appearance.setMode(ThemeMode.system);
      await tester.pumpAndSettle();
      expect(current(), Brightness.dark);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      expect(current(), Brightness.light);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Android configuration corrects stale Flutter brightness and respects manual mode',
    (tester) async {
      const channel = MethodChannel('xingyue/appearance');
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (_) async => 'dark',
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      final state = AppState(TestClient());
      await tester.pumpWidget(XingyueApp(state: state));
      await tester.pumpAndSettle();
      Brightness current() =>
          Theme.of(tester.element(find.byType(BrandLogo))).brightness;
      expect(current(), Brightness.dark);
      await state.appearance.setMode(ThemeMode.light);
      await tester.pumpAndSettle();
      expect(current(), Brightness.light);
      await state.appearance.setMode(ThemeMode.system);
      await tester.pumpAndSettle();
      expect(current(), Brightness.dark);
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'xingyue/appearance',
        const StandardMethodCodec().encodeMethodCall(
          const MethodCall('changed', 'light'),
        ),
        (_) {},
      );
      await tester.pumpAndSettle();
      expect(current(), Brightness.light);
      await tester.pumpWidget(const SizedBox());
    },
  );
  test(
    'saved paint is shared by selected car and other vehicle list previews',
    () async {
      final state = AppState(TestClient());
      state.selected = {'vin': 'A', 'colorName': '极光银'};
      state.garage.data['carAppearance'] = {
        'A': {'paint': 0xff1f4b8f},
        'B': {'paint': 0xff9c2028},
      };
      expect(CarLook.of(state).paint, const Color(0xff1f4b8f));
      expect(
        CarLook.paintForVehicle(state, {'vin': 'A'}),
        CarLook.of(state).paint,
      );
      expect(
        CarLook.paintForVehicle(state, {'vin': 'B'}),
        const Color(0xff9c2028),
      );
      expect(
        CarLook.paintForVehicle(state, {'vin': 'C', 'colorName': '极光银'}),
        carPaints['极光银'],
      );
    },
  );
}
