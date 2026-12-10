import 'package:flutter/foundation.dart';
import 'app_log.dart';
import '../api/geely_client.dart';
import '../api/features.dart';
import '../models/control_command.dart';
import '../models/garage_store.dart';

class CommandJob extends ChangeNotifier {
  final GeelyClient client;
  final GarageStore store;
  final Json car;
  final ControlCommand command;
  final Duration pollDelay;
  final Duration timeout;
  final bool Function()? stillValid;
  final bool Function()? canSubmit;
  final created = DateTime.now();
  late final String? scope;
  String stage = '正在提交', detail = '请求将直接发送至吉利服务';
  String? sessionId;
  bool ended = false;
  CommandJob({
    required this.client,
    required this.store,
    required this.car,
    required this.command,
    this.pollDelay = const Duration(seconds: 3),
    this.timeout = const Duration(seconds: 45),
    this.stillValid,
    this.canSubmit,
  }) {
    scope = store.accountKey;
  }
  bool get valid =>
      client.loggedIn &&
      scope == store.accountKey &&
      (stillValid?.call() ?? true);
  Future<void> save() async {
    if (!valid) {
      return;
    }
    await store.upsert('commands', '${car['vin']}', {
      'id': '${created.microsecondsSinceEpoch}',
      'title': command.title,
      'time': created.toIso8601String(),
      'stage': stage,
      'detail': detail,
      'sessionId': sessionId,
    });
  }

  void update(String status, String message, {bool terminal = false}) {
    stage = status;
    AppLog.instance.command(status);
    detail = message;
    ended = terminal;
    notifyListeners();
  }

  static bool successful(dynamic code) => '$code' == '3';
  static bool failed(dynamic code) => ['2', '4', '5'].contains('$code');
  Future<void> start() async {
    try {
      await save();
      if (!valid) {
        ended = true;
        return;
      }
      if (canSubmit != null && !canSubmit!()) {
        update('已取消', '车辆状态已变更，本次未发送', terminal: true);
        await save();
        return;
      }
      final result = await client.submitControl(car, {
        ...command.body,
        'traceId': client.nonce(),
      });
      sessionId = result['sessionId']?.toString();
      if (sessionId == null || sessionId!.isEmpty) {
        update('结果待确认', '未收到明确指令编号，请刷新车辆状态核对。', terminal: true);
        await save();
        return;
      }
      update('等待车辆响应', '指令已受理，正在查询执行结果');
      await save();
      final deadline = DateTime.now().add(timeout);
      while (valid && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(pollDelay);
        if (!valid) {
          ended = true;
          return;
        }
        final remaining = deadline.difference(DateTime.now());
        if (remaining <= Duration.zero) {
          break;
        }
        final data = await client
            .controlResult(car, sessionId!)
            .timeout(remaining);
        if (successful(data['status'])) {
          update('执行成功', '${data['description'] ?? '车辆已确认执行'}', terminal: true);
          await save();
          return;
        }
        if (failed(data['status'])) {
          update(
            '执行失败',
            '${data['description'] ?? '请检查车辆状态后重试'}',
            terminal: true,
          );
          await save();
          return;
        }
        update('等待车辆响应', '${data['description'] ?? '正在等待车辆确认'}');
      }
      update('结果待确认', '车辆尚未给出明确结果，请刷新状态核对。不要重复提交同一操作。', terminal: true);
      await save();
    } catch (e) {
      update('结果待确认', '$e\n请先核对实际车况，不要重复提交。', terminal: true);
      try {
        await save();
      } catch (_) {}
    }
  }
}
