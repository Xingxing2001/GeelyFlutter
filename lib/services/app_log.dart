import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Diagnostic events contain fixed categories and numbers, never request data.
class AppLog extends ChangeNotifier {
  static final instance = AppLog();
  final List<Map<String, dynamic>> _events = [];
  List<Map<String, dynamic>> get events => List.unmodifiable(_events);
  File? _file;
  Timer? _timer;
  Future<void> _writes = Future.value();
  Future<void>? _opening;
  Future<void> initialize() => _opening ??= _load();
  Future<void> _load() async {
    try {
      final dir = await getApplicationSupportDirectory();
      _file = File('${dir.path}/diagnostics.json');
      if (await _file!.exists()) {
        final old = jsonDecode(await _file!.readAsString());
        if (old is List) {
          _events.insertAll(
            0,
            old.whereType<Map>().map((r) => Map<String, dynamic>.from(r)),
          );
        }
      }
      _trim();
      notifyListeners();
      await flush();
    } catch (_) {
      // Diagnostics must never stop startup or a vehicle request.
    }
  }

  void _trim() {
    if (_events.length > 400) _events.removeRange(0, _events.length - 400);
  }

  void _add(Map<String, dynamic> event) {
    _events.add({'time': DateTime.now().toIso8601String(), ...event});
    _trim();
    notifyListeners();
    if (_file != null) {
      _timer?.cancel();
      _timer = Timer(const Duration(milliseconds: 500), () {
        flush();
      });
    }
  }

  void lifecycle(String event) => _add({'kind': 'app', 'event': event});
  void command(String stage) => _add({'kind': 'control', 'stage': stage});
  void request(Uri uri, String method, int? http, int elapsed, String result) {
    final path = uri.path;
    final category = switch (path) {
      _ when path.contains('captcha') => '图形验证',
      _ when path.contains('sms') => '短信验证',
      _ when path.contains('login') => '账号登录',
      _ when path.contains('refresh') => '会话续期',
      _ when path.contains('remoteControl/control') => '车控提交',
      _ when path.contains('queryProcessResult') => '车控结果',
      _ when path.contains('vehicle/status') => '车辆状态',
      _ when path.contains('favorite-vehicles') => '车辆列表',
      _ when path.contains('vehicle-detail') => '车辆资料',
      _ when path.contains('journalLog') => '行车日志',
      _ => '其他接口',
    };
    _add({
      'kind': 'request',
      'api': category,
      'method': method,
      'http': http,
      'elapsedMs': elapsed,
      'result': result,
    });
  }

  Future<void> flush({bool reportFailure = false}) {
    _timer?.cancel();
    final file = _file;
    if (file == null) return Future.value();
    final snapshot = jsonEncode(_events);
    final write = _writes.then((_) async {
      final temp = File('${file.path}.tmp');
      await temp.writeAsString(snapshot, flush: true);
      await temp.rename(file.path);
    });
    _writes = write.catchError((Object _) {});
    return reportFailure ? write : _writes;
  }

  Future<void> clear() async {
    await initialize();
    _events.clear();
    notifyListeners();
    await flush(reportFailure: true);
  }

  Future<String> export(String version) async {
    await initialize();
    await flush();
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'Geely Relay',
      'version': version,
      'platform': Platform.operatingSystem,
      'exportedAt': DateTime.now().toIso8601String(),
      'events': _events,
    });
  }
}
