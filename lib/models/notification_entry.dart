import 'dart:convert';
import 'package:crypto/crypto.dart';
import '../api/geely_client.dart';

enum NotificationKind { control, vehicle }

enum NotificationOutcome { success, failure, pending, unknown, reminder }

DateTime? notificationTime(dynamic raw) {
  final number = num.tryParse('$raw');
  if (number != null && number.isFinite && number > 0) {
    final ms = number < 100000000000 ? number * 1000 : number;
    if (ms.abs() <= 8640000000000000) {
      return DateTime.fromMillisecondsSinceEpoch(ms.toInt()).toLocal();
    }
    return null;
  }
  return DateTime.tryParse('$raw')?.toLocal();
}

class NotificationEntry {
  final String id, title, description, status, revision;
  final NotificationKind kind;
  final NotificationOutcome outcome;
  final DateTime? time;
  final String? resultCode;
  const NotificationEntry({
    required this.id,
    required this.title,
    required this.description,
    required this.status,
    required this.kind,
    required this.outcome,
    required this.time,
    required this.revision,
    this.resultCode,
  });

  static String _digest(Object value) =>
      sha256.convert(utf8.encode(jsonEncode(value))).toString();
  static String _text(dynamic raw, String fallback) =>
      raw == null || '$raw'.trim().isEmpty ? fallback : '$raw'.trim();

  factory NotificationEntry.command(Json row) {
    final stage = _text(row['stage'], '结果待确认');
    final outcome = switch (stage) {
      '执行成功' => NotificationOutcome.success,
      '执行失败' => NotificationOutcome.failure,
      '正在提交' || '等待车辆响应' => NotificationOutcome.pending,
      _ => NotificationOutcome.unknown,
    };
    final description = _text(row['detail'], switch (outcome) {
      NotificationOutcome.success => '车辆已确认执行完成',
      NotificationOutcome.failure => '车辆未能完成操作，请核对车况',
      NotificationOutcome.pending => '等待车辆返回执行结果',
      _ => '尚未收到明确结果，请刷新车况核对',
    });
    return NotificationEntry(
      id: 'command:${row['id'] ?? _digest([row['title'], row['time']])}',
      title: _text(row['title'], '车辆指令'),
      description: description,
      status: stage == '等待车辆响应' ? '已下发' : stage,
      kind: NotificationKind.control,
      outcome: outcome,
      time: notificationTime(row['time']),
      revision: _digest([
        stage,
        description,
        row['resultStatus'],
        row['descriptionCode'],
      ]),
      resultCode: row['descriptionCode']?.toString(),
    );
  }

  factory NotificationEntry.vehicle(Json row, {String source = 'remote'}) {
    final fence = source == 'fence';
    final title = _text(
      row['title'] ?? row['msgTitle'],
      fence
          ? '车辆已${_text(row['event'], '到达')}「${_text(row['name'], '围栏')}」围栏'
          : '车辆消息',
    );
    final description = _text(
      row['content'] ?? row['msgContent'],
      fence ? '车辆已到达设置的提醒范围，位置同步可能稍有延迟。' : '点击查看消息详情',
    );
    final rawTime = row['createTime'] ?? row['time'] ?? row['detectedAt'];
    final identity =
        row['id'] ??
        row['msgId'] ??
        row['messageId'] ??
        _digest([title, description, rawTime]);
    return NotificationEntry(
      id: '$source:$identity',
      title: title,
      description: description,
      status: fence ? '电子围栏' : '车辆提醒',
      kind: NotificationKind.vehicle,
      outcome: NotificationOutcome.reminder,
      time: notificationTime(rawTime) ?? notificationTime(row['detectedAt']),
      revision: _digest([title, description, rawTime]),
    );
  }
}
