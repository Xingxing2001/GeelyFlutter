import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Device preference: login and signed-in pages share the same display mode.
class AppearanceStore extends ChangeNotifier {
  static const preferenceKey = 'appearance.mode.v2';
  final FlutterSecureStorage storage;
  ThemeMode _mode = ThemeMode.system;
  bool busy = false;

  AppearanceStore({FlutterSecureStorage? storage})
    : storage = storage ?? const FlutterSecureStorage();

  ThemeMode get mode => _mode;
  String get name => label(_mode);
  static String label(ThemeMode mode) => switch (mode) {
    ThemeMode.system => '跟随系统',
    ThemeMode.light => '浅色',
    ThemeMode.dark => '深色',
  };

  Future<void> initialize() async {
    try {
      final saved = await storage.read(key: preferenceKey);
      _mode =
          ThemeMode.values.where((mode) => mode.name == saved).firstOrNull ??
          ThemeMode.system;
    } catch (_) {
      _mode = ThemeMode.system;
    }
    notifyListeners();
  }

  Future<void> setMode(ThemeMode mode) async {
    if (busy || _mode == mode) return;
    busy = true;
    notifyListeners();
    try {
      await storage.write(key: preferenceKey, value: mode.name);
      _mode = mode;
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}
