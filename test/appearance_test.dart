import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:xingyue_app/models/appearance_store.dart';

class FailingStorage extends FlutterSecureStorage {
  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => throw PlatformException(code: 'storage_unavailable');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  test(
    'display mode defaults to system and ignores previous photo choices',
    () async {
      FlutterSecureStorage.setMockInitialValues({
        'appearance.v1': '{"choices":{"main":"custom","login":"mountain"}}',
      });
      final store = AppearanceStore();
      await store.initialize();
      expect(store.mode, ThemeMode.system);
      expect(store.name, '跟随系统');
    },
  );
  test('all display choices persist independently of account state', () async {
    final store = AppearanceStore();
    for (final mode in [ThemeMode.dark, ThemeMode.light, ThemeMode.system]) {
      await store.setMode(mode);
      final restored = AppearanceStore();
      await restored.initialize();
      expect(restored.mode, mode);
      expect(store.busy, false);
    }
  });
  test('invalid preference falls back to system', () async {
    FlutterSecureStorage.setMockInitialValues({
      AppearanceStore.preferenceKey: 'custom',
    });
    final store = AppearanceStore();
    await store.initialize();
    expect(store.mode, ThemeMode.system);
  });
  test('failed save preserves mode and releases busy state', () async {
    final store = AppearanceStore(storage: FailingStorage());
    await expectLater(
      store.setMode(ThemeMode.dark),
      throwsA(isA<PlatformException>()),
    );
    expect(store.mode, ThemeMode.system);
    expect(store.busy, false);
  });
}
