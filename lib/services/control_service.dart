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
  bool? expressControl;
  String? resultStatus, descriptionCode;
  bool ended = false;
  Future<void>? _running;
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
      'expressControl': expressControl,
      'resultStatus': resultStatus,
      'descriptionCode': descriptionCode,
    });
  }

  void update(String status, String message, {bool terminal = false}) {
    stage = status;
    AppLog.instance.command(status);
    detail = message;
    ended = terminal;
    notifyListeners();
  }

  // ProcessResultRsp uses 1=success, 2=failure. Push serviceResult uses a
  // different enum (0=success, 3=sent); never apply it to this query response.
  static bool successful(dynamic code) => '$code' == '1';
  static bool failed(dynamic code) => '$code' == '2';
  Future<void> start() => _running ??= _start();
  Future<void> _start() async {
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
        ...command.bodyForVehicle(car),
        'traceId': client.nonce(),
      });
      sessionId = result['sessionId']?.toString();
      expressControl = result['expressControl'] is bool
          ? result['expressControl'] as bool
          : null;
      if (!valid) {
        ended = true;
        return;
      }
      if (sessionId == null || sessionId!.isEmpty) {
        update('结果待确认', '未收到明确指令编号，请刷新车辆状态核对。', terminal: true);
        await save();
        return;
      }
      update('等待车辆响应', '指令已受理，正在查询执行结果');
      await save();
      final deadline = DateTime.now().add(timeout);
      while (valid) {
        await Future<void>.delayed(pollDelay);
        if (!valid) {
          ended = true;
          return;
        }
        final remaining = deadline.difference(DateTime.now());
        final lastRead = remaining <= Duration.zero;
        Json data;
        try {
          // Android may suspend timers in the background. Reconcile once even
          // after the deadline so a completed command can be shown on return.
          data = await client
              .controlResult(car, sessionId!)
              .timeout(lastRead ? const Duration(seconds: 8) : remaining);
        } catch (_) {
          // A lost read response does not cancel a command already accepted by
          // the vehicle. Retry only the result query, never the submission.
          if (!valid) {
            ended = true;
            return;
          }
          update('等待车辆响应', '结果查询暂时中断，正在继续确认');
          if (lastRead) break;
          continue;
        }
        if (!valid) {
          ended = true;
          return;
        }
        resultStatus = data['status']?.toString();
        descriptionCode = data['descriptionCode']?.toString();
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
        if (lastRead) break;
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
