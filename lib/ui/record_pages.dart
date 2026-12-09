import 'dart:convert';
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/app_state.dart';
import 'components.dart';
import 'design.dart';
import '../models/fuel_ledger.dart';
import 'ledger_charts.dart';

class RecordsPage extends StatefulWidget {
  final AppState state;
  final bool fuel;
  final Map<String, dynamic>? initialEvent;
  const RecordsPage({
    super.key,
    required this.state,
    this.fuel = false,
    this.initialEvent,
  });
  @override
  State<RecordsPage> createState() => _RecordsState();
}

class _RecordsState extends State<RecordsPage> {
  String get bucket => widget.fuel ? 'fuelLogs' : 'expenses';
  @override
  void initState() {
    super.initState();
    if (widget.initialEvent != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) edit(context, event: widget.initialEvent);
      });
    }
  }

  List<Map<String, dynamic>> get rows =>
      widget.fuel
            ? widget.state.garage.records('fuelLogs', widget.state.vin)
            : [
                ...widget.state.garage.records('expenses', widget.state.vin),
                ...widget.state.garage
                    .records('fuelLogs', widget.state.vin)
                    .map((r) => {...r, '_fuel': true}),
              ]
        ..sort((a, b) => '${b['time']}'.compareTo('${a['time']}'));

  @override
  Widget build(BuildContext c) => AppPage(
    title: widget.fuel ? '加油记录' : '用车账本',
    actions: [
      IconButton(
        tooltip: '导出记录',
        onPressed: () => export(c),
        icon: const Icon(Icons.ios_share_rounded),
      ),
    ],
    bottom: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: FilledButton(
          onPressed: () => edit(c),
          child: Text(widget.fuel ? '记一笔加油' : '记一笔费用'),
        ),
      ),
    ),
    child: StateView(
      state: widget.state,
      builder: (c) {
        final rows = this.rows;
        final fuelRows = widget.state.garage.records(
              'fuelLogs',
              widget.state.vin,
            ),
            expenseRows = widget.state.garage.records(
              'expenses',
              widget.state.vin,
            );
        final stats = FuelLedger.summary(fuelRows, expenseRows);
        final total = rows.fold<double>(
          0,
          (s, r) => s + ((r['amount'] as num?)?.toDouble() ?? 0),
        );
        final liters = rows.fold<double>(
          0,
          (s, r) => s + ((r['liters'] as num?)?.toDouble() ?? 0),
        );
        String n(dynamic v, [int d = 1]) =>
            v is num && v.isFinite ? v.toStringAsFixed(d) : '—';
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            SoftCard(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '累计${widget.fuel ? '加油' : '支出'}',
                    style: type(14, color: mutedOf(c)),
                  ),
                  const SizedBox(height: 8),
                  Figure(money(total), '', size: 44, weight: FontWeight.w300),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      for (final (v, u, l)
                          in widget.fuel
                              ? [
                                  ('${rows.length}', '次', '加油次数'),
                                  (liters.toStringAsFixed(1), 'L', '加油量'),
                                  (
                                    liters > 0 ? n(total / liters, 2) : '—',
                                    '元/L',
                                    '平均油价',
                                  ),
                                ]
                              : [
                                  ('${rows.length}', '笔', '记录'),
                                  (n(stats['lPer100']), 'L/100km', '实测油耗'),
                                  (n(stats['costPer100']), '元', '百公里油费'),
                                ])
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Figure(v, u, size: 19),
                              const SizedBox(height: 5),
                              Text(l, style: type(12, color: mutedOf(c))),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (widget.fuel)
              for (final event in widget.state.garage.fuelEvents(
                widget.state.vin,
              ))
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: SoftCard(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const IconBadge(
                        Icons.local_gas_station_outlined,
                      ),
                      title: const Text('有一笔加油待补录'),
                      subtitle: Text(displayTime(event['reportAt'])),
                      trailing: TextButton(
                        onPressed: () => edit(c, event: event),
                        child: const Text('补录'),
                      ),
                    ),
                  ),
                ),
            if (rows.isNotEmpty) ...[
              const SizedBox(height: 12),
              LedgerCharts(
                fuel: fuelRows,
                expenses: widget.fuel ? const [] : expenseRows,
              ),
            ],
            if (rows.isEmpty)
              EmptyView(
                '还没有记录',
                widget.fuel ? '记下第一次加油，开始统计真实油耗' : '记下第一笔，建立自己的用车账本',
                icon: widget.fuel
                    ? Icons.local_gas_station_outlined
                    : Icons.account_balance_wallet_outlined,
              ),
            for (final (i, row) in rows.indexed) ...[
              if (i == 0 || _month(rows[i - 1]) != _month(row))
                SectionTitle(
                  _month(row),
                  detail: money(
                    rows
                        .where((r) => _month(r) == _month(row))
                        .fold(
                          0.0,
                          (a, r) =>
                              a + ((r['amount'] as num?)?.toDouble() ?? 0),
                        ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SoftCard(
                  padding: EdgeInsets.zero,
                  child: InkWell(
                    onTap: () => edit(c, row: row),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          IconBadge(
                            expenseIcon('${row['category'] ?? '加油'}'),
                            size: 44,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${row['category'] ?? '加油'}',
                                  style: type(16, weight: FontWeight.w500),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  [
                                    displayTime(row['time']).split(' ').first,
                                    if (row['liters'] is num)
                                      '${n(row['liters'])} L',
                                    if ('${row['note'] ?? ''}'.isNotEmpty)
                                      '${row['note']}',
                                  ].join(' · '),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: type(12, color: mutedOf(c)),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            money((row['amount'] as num?) ?? 0),
                            style: type(18, weight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    ),
  );
  static String _month(Map<String, dynamic> r) {
    final d = fuelTime(r['time']);
    return d == null ? '时间未知' : '${d.year}年${d.month}月';
  }

  Future<void> edit(
    BuildContext c, {
    Map<String, dynamic>? row,
    Map<String, dynamic>? event,
  }) async {
    final vin = widget.state.vin, scope = widget.state.garage.accountKey;
    bool valid() =>
        mounted &&
        widget.state.loggedIn &&
        widget.state.vin == vin &&
        widget.state.garage.accountKey == scope;
    if (!valid() || (event != null && event['vin'] != vin)) return;
    final editingFuel = widget.fuel || row?['_fuel'] == true;
    final editBucket = editingFuel ? 'fuelLogs' : 'expenses';
    var saving = false, fullTank = row?['fullTank'] == true;

    final amount = TextEditingController(
          text: row?['amount']?.toString() ?? '',
        ),
        liters = TextEditingController(text: row?['liters']?.toString() ?? ''),
        odo = TextEditingController(
          text:
              row?['odometer']?.toString() ??
              event?['odometer']?.toString() ??
              '${widget.state.status['additionalMaintenanceStatus']?['odometer'] ?? ''}',
        ),
        note = TextEditingController(text: row?['note'] ?? '');
    var category = row?['category'] ?? (editingFuel ? '加油' : '停车');
    var date = fuelTime(row?['time'] ?? event?['reportAt']) ?? DateTime.now();
    final form = GlobalKey<FormState>();
    final route = ModalBottomSheetRoute<void>(
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, set) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            MediaQuery.viewInsetsOf(sheet).bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row == null ? (editingFuel ? '录入加油信息' : '添加费用') : '编辑记录',
                    style: type(22, weight: FontWeight.w500),
                  ),
                  const SizedBox(height: 20),
                  if (!editingFuel)
                    DropdownButtonFormField<String>(
                      initialValue: category,
                      items: [
                        for (final s in ['停车', '保险', '保养', '维修', '过路费', '其他'])
                          DropdownMenuItem(value: s, child: Text(s)),
                      ],
                      onChanged: (v) => category = v!,
                    ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: amount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: editingFuel ? '付款金额（元）' : '金额（元）',
                    ),
                    validator: (v) {
                      final n = double.tryParse(v ?? '');
                      return n == null || !n.isFinite || n <= 0 || n > 1000000
                          ? '请输入有效金额'
                          : null;
                    },
                  ),
                  if (editingFuel) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: liters,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(labelText: '加油量（L）'),
                      validator: (v) {
                        final n = double.tryParse(v ?? '');
                        return n == null || !n.isFinite || n <= 0 || n > 200
                            ? '请输入有效加油量'
                            : null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      validator: (v) {
                        final n = fuelNumber(v);
                        return n == null || n > 10000000 ? '请输入有效总里程' : null;
                      },
                      controller: odo,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: '加油时总里程（km）',
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('本次已加满'),
                      value: fullTank,
                      onChanged: saving ? null : (v) => set(() => fullTank = v),
                    ),
                  ],
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('发生时间'),
                    subtitle: Text(displayTime(date.toIso8601String())),
                    trailing: const Icon(Icons.edit_calendar_outlined),
                    onTap: () async {
                      final selected = await showDatePicker(
                        context: sheet,
                        initialDate: date,
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now(),
                      );
                      if (selected != null) {
                        set(
                          () => date = DateTime(
                            selected.year,
                            selected.month,
                            selected.day,
                            date.hour,
                            date.minute,
                          ),
                        );
                      }
                    },
                  ),
                  TextFormField(
                    controller: note,
                    maxLength: 120,
                    decoration: const InputDecoration(labelText: '备注（可选）'),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () async {
                      if (!(form.currentState?.validate() ?? false)) {
                        return;
                      }
                      if (saving || !valid()) return;
                      set(() => saving = true);
                      try {
                        final record = <String, dynamic>{
                          ...?row,
                          'amount': double.parse(amount.text),
                          'liters': editingFuel
                              ? double.parse(liters.text)
                              : null,
                          'odometer': double.tryParse(odo.text),
                          'category': category,
                          'note': note.text.trim(),
                          'time': date.toIso8601String(),
                          if (editingFuel) 'fullTank': fullTank,
                        }..remove('_fuel');
                        if (editingFuel) {
                          await widget.state.garage.saveFuel(
                            vin,
                            record,
                            eventId: event?['id'] ?? row?['eventId'],
                          );
                        } else {
                          await widget.state.garage.upsert(
                            editBucket,
                            vin,
                            record,
                          );
                        }
                        if (sheet.mounted && valid()) {
                          Navigator.pop(sheet);
                        }
                      } catch (_) {
                        if (sheet.mounted) {
                          set(() => saving = false);
                          toast(sheet, '保存失败，请重试', success: false);
                        }
                      }
                    },
                    child: const Text('保存'),
                  ),
                  if (row != null)
                    TextButton(
                      onPressed: saving
                          ? null
                          : () async {
                              if (!valid()) return;
                              if (await confirm(
                                sheet,
                                '删除记录？',
                                '仅删除本机的这条记录。',
                                action: '删除',
                                danger: true,
                              )) {
                                if (!valid()) return;
                                await widget.state.garage.remove(
                                  editBucket,
                                  '${row['id']}',
                                );
                                if (sheet.mounted) {
                                  Navigator.pop(sheet);
                                }
                              }
                            },
                      child: const Text('删除记录'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await Navigator.of(c).push(route);
    await route.completed;
    amount.dispose();
    liters.dispose();
    odo.dispose();
    note.dispose();
  }

  Future<void> export(BuildContext c) async {
    final rows = this.rows;
    final vin = widget.state.vin, scope = widget.state.garage.accountKey;
    if (rows.isEmpty) {
      toast(c, '暂无可导出的记录');
      return;
    }
    try {
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/xingyue-$bucket.json');
      await f.writeAsString(const JsonEncoder.withIndent('  ').convert(rows));
      if (!c.mounted ||
          !widget.state.loggedIn ||
          widget.state.vin != vin ||
          widget.state.garage.accountKey != scope) {
        return;
      }
      final box = c.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(f.path)],
          subject: widget.fuel ? '加油记录' : '用车账本',
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (_) {
      if (c.mounted) {
        toast(c, '导出失败，请重试', success: false);
      }
    }
  }
}
