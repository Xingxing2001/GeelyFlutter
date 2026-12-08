import 'package:material_ui/material_ui.dart';
import '../api/geely_client.dart';
import '../api/features.dart';
import '../models/app_state.dart';
import 'components.dart';
import 'design.dart';

class SharingPage extends StatefulWidget {
  final AppState state;
  const SharingPage({super.key, required this.state});
  @override
  State<SharingPage> createState() => _SharingState();
}

class _SharingState extends State<SharingPage> {
  int tab = 0, generation = 0;
  late Future<dynamic> future;
  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    future = widget.state.selected == null
        ? Future.value([])
        : widget.state.client.shareList(
            widget.state.selected!,
            received: tab == 1,
            history: tab == 2,
          );
  }

  @override
  Widget build(BuildContext c) => AppPage(
    title: '车辆分享',
    actions: [
      IconButton(
        tooltip: '接收邀请',
        onPressed: () => pushPage(c, AcceptInvitePage(state: widget.state)),
        icon: const Icon(Icons.move_to_inbox_outlined),
      ),
    ],
    bottom: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: FilledButton(
          onPressed: widget.state.selected?['ownerFlag'] == true
              ? () async {
                  await pushPage(c, CreateSharePage(state: widget.state));
                  if (mounted) {
                    setState(load);
                  }
                }
              : null,
          child: const Text('创建车辆分享'),
        ),
      ),
    ),
    child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('让信任的人一起用车', style: type(24, weight: FontWeight.w500)),
        const SizedBox(height: 8),
        Text('授权范围和状态以吉利服务返回为准', style: type(12, color: mutedOf(c))),
        const SizedBox(height: 22),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('我分享的')),
            ButtonSegment(value: 1, label: Text('收到的')),
            ButtonSegment(value: 2, label: Text('历史')),
          ],
          selected: {tab},
          onSelectionChanged: (s) => setState(() {
            tab = s.first;
            load();
          }),
        ),
        const SizedBox(height: 20),
        FutureBuilder(
          future: future,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(35),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              );
            }
            if (s.hasError) {
              return EmptyView(
                '分享数据暂不可用',
                '${s.error}',
                onRetry: () => setState(load),
              );
            }
            final list = objectList(s.data);
            if (list.isEmpty) {
              return const EmptyView(
                '暂无车辆分享',
                '创建分享后，在这里查看邀请与授权状态。',
                icon: Icons.people_outline_rounded,
              );
            }
            return Column(
              children: [
                for (final row in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SoftCard(
                      padding: EdgeInsets.zero,
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(16),
                        leading: CircleAvatar(
                          backgroundColor: Theme.of(
                            c,
                          ).colorScheme.surfaceContainerHighest,
                          child: const Icon(Icons.person_outline_rounded),
                        ),
                        title: Text(
                          '${row['shareName'] ?? row['toUserName'] ?? row['messageName'] ?? '车辆授权'}',
                        ),
                        subtitle: Text(
                          '${displayTime(row['endTime'])}\n${shareStatus(row['status'])}',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () async {
                          await pushPage(
                            c,
                            ShareDetailPage(
                              state: widget.state,
                              record: row,
                              received: tab == 1,
                            ),
                          );
                          if (mounted) {
                            setState(load);
                          }
                        },
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

String shareStatus(dynamic status) =>
    {
      '1': '待接受',
      '2': '已取消',
      '3': '车主取消',
      '4': '未开始',
      '5': '已接受',
      '6': '已结束',
      '7': '已拒绝',
      '8': '已失效',
      '9': '已完成',
      '10': '已删除',
      '11': '已删除',
      '12': '待车辆联网后结束',
      '13': '已删除',
    }['$status'] ??
    '状态待确认';

class CreateSharePage extends StatefulWidget {
  final AppState state;
  final Json? existing;
  const CreateSharePage({super.key, required this.state, this.existing});
  @override
  State<CreateSharePage> createState() => _CreateShareState();
}

class _CreateShareState extends State<CreateSharePage> {
  final phone = TextEditingController(), name = TextEditingController();
  final form = GlobalKey<FormState>();
  late Future<dynamic> options;
  Set<String> chosen = {};
  bool busy = false;
  DateTime start = DateTime.now(),
      end = DateTime.now().add(const Duration(hours: 24));
  @override
  void initState() {
    super.initState();
    options = widget.state.client.shareServices(widget.state.selected!);
    final record = widget.existing;
    if (record != null) {
      phone.text = '${record['toUserPhone'] ?? record['shareMobile'] ?? ''}';
      name.text = '${record['shareName'] ?? record['remark'] ?? ''}';
      chosen = ((record['serviceCodeList'] as List?) ?? [])
          .map((e) => '$e')
          .toSet();
      DateTime? parse(dynamic v) {
        final n = int.tryParse('$v');
        return n == null
            ? DateTime.tryParse('$v')
            : DateTime.fromMillisecondsSinceEpoch(
                n < 100000000000 ? n * 1000 : n,
              );
      }

      start = parse(record['startTime']) ?? start;
      end = parse(record['endTime']) ?? end;
    }
  }

  @override
  void dispose() {
    phone.dispose();
    name.dispose();
    super.dispose();
  }

  Future<void> date(bool beginning) async {
    final now = DateTime.now();
    final value = await showDatePicker(
      context: context,
      initialDate:
          (beginning ? start : end).isBefore(
            DateTime(now.year, now.month, now.day),
          )
          ? now
          : (beginning ? start : end),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (value == null || !mounted) {
      return;
    }
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(beginning ? start : end),
    );
    if (time != null) {
      setState(() {
        final d = DateTime(
          value.year,
          value.month,
          value.day,
          time.hour,
          time.minute,
        );
        if (beginning) {
          start = d;
        } else {
          end = d;
        }
      });
    }
  }

  Future<void> publish() async {
    if (!(form.currentState?.validate() ?? false)) {
      return;
    }
    if (chosen.isEmpty) {
      toast(context, '请选择授权权限', success: false);
      return;
    }
    if (!end.isAfter(start) || !end.isAfter(DateTime.now())) {
      toast(context, '结束时间必须晚于开始时间和现在', success: false);
      return;
    }
    if (!await confirm(
      context,
      widget.existing == null ? '确认创建分享？' : '确认更新授权？',
      '接收人：${phone.text}\n有效期：${displayTime(end.toIso8601String())}\n将向吉利服务创建真实车辆授权。',
      action: widget.existing == null ? '创建分享' : '更新授权',
    )) {
      return;
    }
    setState(() => busy = true);
    try {
      final client = widget.state.client, car = widget.state.selected!;
      if (widget.existing != null) {
        await client.updateShare(car, {
          'shareId': widget.existing!['shareId'] ?? widget.existing!['id'],
          'remark': name.text.trim(),
          'serviceCodeList': chosen.toList(),
          'startTime': start.millisecondsSinceEpoch ~/ 1000,
          'endTime': end.millisecondsSinceEpoch ~/ 1000,
        });
        if (mounted) {
          Navigator.pop(context);
          toast(context, '授权更新请求已提交，请刷新核对');
        }
        return;
      }
      final result = await client.createShare(car, {
        'modelCode': car['modelCode'],
        'toUserPhone': phone.text.trim(),
        'messageName': name.text.trim(),
        'shareName': name.text.trim(),
        'ownerPhone': client.phone,
        'ownerId': car['userId'] ?? client.session['account']?['userId'],
        'deviceId': client.deviceId,
        'systemType': 'Android',
        'startTime': start.millisecondsSinceEpoch ~/ 1000,
        'endTime': end.millisecondsSinceEpoch ~/ 1000,
        'serviceCodeList': chosen.toList(),
        'carinfo': {
          'vin': car['vin'],
          'plateNo': car['plateNo'],
          'modelCode': car['modelCode'],
        },
        'shareType': 1,
      });
      if (!mounted) {
        return;
      }
      if (result is! Map || result['shareId'] == null) {
        throw const GeelyException('未收到明确授权编号，请刷新分享列表核对结果');
      }
      Navigator.pop(context);
      toast(context, '分享请求已提交，请在列表查看接受状态');
    } catch (e) {
      if (mounted) {
        toast(context, '$e', success: false);
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext c) => AppPage(
    title: widget.existing == null ? '创建分享' : '编辑授权',
    bottom: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: FilledButton(
          onPressed: busy ? null : publish,
          child: Text(
            busy
                ? '正在提交…'
                : widget.existing == null
                ? '确认创建'
                : '保存修改',
          ),
        ),
      ),
    ),
    child: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SizedBox.shrink(),
          const SizedBox(height: 20),
          TextFormField(
            controller: name,
            maxLength: 20,
            decoration: const InputDecoration(
              labelText: '备注名称',
              hintText: '例如：家人',
            ),
            validator: (v) => (v ?? '').trim().isEmpty ? '请输入备注名称' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: phone,
            enabled: widget.existing == null,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: '接收人手机号'),
            validator: (v) =>
                RegExp(r'^1\d{10}$').hasMatch(v ?? '') ? null : '请输入正确手机号',
          ),
          const SizedBox(height: 20),
          SoftCard(
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('开始时间'),
                  subtitle: Text(displayTime(start.toIso8601String())),
                  trailing: const Icon(Icons.edit_calendar_outlined),
                  onTap: () => date(true),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('结束时间'),
                  subtitle: Text(displayTime(end.toIso8601String())),
                  trailing: const Icon(Icons.edit_calendar_outlined),
                  onTap: () => date(false),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('授权权限', style: type(17, weight: FontWeight.w500)),
          const SizedBox(height: 12),
          FutureBuilder(
            future: options,
            builder: (c, s) {
              if (s.connectionState != ConnectionState.done) {
                return const Center(
                  child: CircularProgressIndicator(strokeWidth: 2),
                );
              }
              if (s.hasError) {
                return EmptyView(
                  '无法获取可授权权限',
                  '${s.error}',
                  onRetry: () => setState(
                    () => options = widget.state.client.shareServices(
                      widget.state.selected!,
                    ),
                  ),
                );
              }
              final groups = objectList(s.data);
              final rows = [
                for (final group in groups) ...objectList(group["services"]),
              ];
              if (rows.isEmpty) {
                return const EmptyView('暂无可授权项目', '请稍后重试');
              }
              return SoftCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (final r in rows)
                      CheckboxListTile(
                        value: chosen.contains(
                          '${r['serviceCode'] ?? r['code']}',
                        ),
                        title: Text(
                          '${r['serviceName'] ?? r['name'] ?? '车辆服务'}',
                        ),
                        onChanged: (v) => setState(() {
                          final code = '${r['serviceCode'] ?? r['code']}';
                          if (code == 'null') {
                            return;
                          }
                          if (v == true) {
                            chosen.add(code);
                          } else {
                            chosen.remove(code);
                          }
                        }),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    ),
  );
}

class ShareDetailPage extends StatelessWidget {
  final AppState state;
  final Json record;
  final bool received;
  const ShareDetailPage({
    super.key,
    required this.state,
    required this.record,
    this.received = false,
  });
  @override
  Widget build(BuildContext c) {
    final id = '${record['shareId'] ?? record['id'] ?? ''}';
    return AppPage(
      title: '授权详情',
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SoftCard(
            child: Column(
              children: [
                InfoRow(
                  '备注',
                  '${record['shareName'] ?? record['toUserName'] ?? '—'}',
                ),
                InfoRow('状态', shareStatus(record['status'])),
                InfoRow('开始时间', displayTime(record['startTime'])),
                InfoRow('结束时间', displayTime(record['endTime'])),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AsyncPanel(
            load: () async {
              final d = await state.client.shareDetail(state.selected!, id);
              return SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('已授予的权限', style: type(17, weight: FontWeight.w500)),
                    const SizedBox(height: 12),
                    Builder(
                      builder: (c) => Text(
                        '${d is Map ? d['serviceNames'] ?? d['permission'] ?? '查看授权权限' : '暂无额外权限信息'}',
                        style: type(14, color: mutedOf(c)),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 22),
          if (received) ...[
            FilledButton(
              onPressed: () => action(c, 'share/accept-no-dk', id, '接受邀请'),
              child: const Text('接受邀请'),
            ),
            OutlinedButton(
              onPressed: () => action(c, 'share/reject', id, '拒绝邀请'),
              child: const Text('拒绝邀请'),
            ),
          ] else ...[
            OutlinedButton(
              onPressed: () async {
                try {
                  final data = await state.client.shareDetail(
                    state.selected!,
                    id,
                  );
                  if (c.mounted) {
                    await pushPage(
                      c,
                      CreateSharePage(
                        state: state,
                        existing: {
                          ...record,
                          if (data is Map) ...Map<String, dynamic>.from(data),
                        },
                      ),
                    );
                  }
                } catch (e) {
                  if (c.mounted) {
                    toast(c, '$e', success: false);
                  }
                }
              },
              child: const Text('调整权限与有效期'),
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () => action(c, 'cancel', id, '撤销授权'),
              child: const Text('撤销授权'),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> action(
    BuildContext c,
    String action,
    String id,
    String label,
  ) async {
    if (id.isEmpty) {
      toast(c, '缺少授权编号，请刷新列表', success: false);
      return;
    }
    if (await confirm(
      c,
      '$label？',
      '确认后将更新这条车辆授权。',
      action: label,
      danger: label.contains('撤销') || label.contains('拒绝'),
    )) {
      try {
        await state.client.shareAction(state.selected!, action, id);
        if (c.mounted) {
          Navigator.pop(c);
          toast(c, '请求已提交，请刷新列表核对');
        }
      } catch (e) {
        if (c.mounted) {
          toast(c, '$e', success: false);
        }
      }
    }
  }
}

class AcceptInvitePage extends StatefulWidget {
  final AppState state;
  const AcceptInvitePage({super.key, required this.state});
  @override
  State<AcceptInvitePage> createState() => _AcceptInviteState();
}

class _AcceptInviteState extends State<AcceptInvitePage> {
  final id = TextEditingController();
  @override
  void dispose() {
    id.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => AppPage(
    title: '查看邀请',
    child: ListView(
      padding: const EdgeInsets.all(22),
      children: [
        const SizedBox.shrink(),
        const SizedBox(height: 22),
        TextField(
          controller: id,
          decoration: const InputDecoration(labelText: '授权编号'),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () {
            if (id.text.trim().isEmpty) {
              toast(c, '请输入授权编号', success: false);
              return;
            }
            pushPage(
              c,
              ShareDetailPage(
                state: widget.state,
                record: {'shareId': id.text.trim()},
                received: true,
              ),
            );
          },
          child: const Text('查看邀请'),
        ),
      ],
    ),
  );
}
