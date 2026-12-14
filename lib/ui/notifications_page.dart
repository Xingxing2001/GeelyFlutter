import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../api/features.dart';
import '../api/geely_client.dart';
import '../models/app_state.dart';
import '../models/notification_entry.dart';
import 'components.dart';
import 'design.dart';

class NotificationsPage extends StatefulWidget {
  final AppState state;
  const NotificationsPage({super.key, required this.state});
  @override
  State<NotificationsPage> createState() => _NotificationsState();
}

class _NotificationsState extends State<NotificationsPage> {
  AppState get state => widget.state;
  List<Json> remote = [];
  int filter = 0, page = 0, generation = 0;
  bool loading = false, hasMore = false;
  int readOperations = 0, readEpoch = 0;
  bool get saving => readOperations > 0;
  String? error, expanded;
  late String scope;
  String get currentScope =>
      '${state.authGeneration}:${state.garage.accountKey}:${state.vin}';

  @override
  void initState() {
    super.initState();
    scope = currentScope;
    state.addListener(changed);
    unawaited(load());
  }

  @override
  void didUpdateWidget(NotificationsPage old) {
    super.didUpdateWidget(old);
    if (old.state != state) {
      old.state.removeListener(changed);
      state.addListener(changed);
      scope = '';
      changed();
    }
  }

  void changed() {
    if (!mounted) return;
    if (scope != currentScope) {
      scope = currentScope;
      generation++;
      remote = [];
      expanded = null;
      readEpoch++;
      readOperations = 0;
      loading = false;
      error = null;
      hasMore = false;
      unawaited(load());
    }
    setState(() {});
  }

  Future<void> load({bool more = false}) async {
    if (loading || !state.loggedIn || state.selected == null) return;
    final token = ++generation, requestedScope = scope;
    final car = Map<String, dynamic>.from(state.selected!);
    final requestedPage = more ? page + 1 : 1;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final rows = objectList(
        await state.client.messages(car, page: requestedPage),
      );
      if (!mounted || token != generation || requestedScope != currentScope) {
        return;
      }
      setState(() {
        remote = more ? [...remote, ...rows] : rows;
        page = requestedPage;
        hasMore = rows.length >= 20;
      });
    } catch (_) {
      if (!mounted || token != generation || requestedScope != currentScope) {
        return;
      }
      setState(() => error = '车辆消息同步失败，本机记录仍可查看');
    } finally {
      if (mounted && token == generation && requestedScope == currentScope) {
        setState(() => loading = false);
      }
    }
  }

  List<NotificationEntry> get entries {
    if (!state.loggedIn || state.vin.isEmpty) return [];
    final rows = [
      for (final row in state.garage.records('commands', state.vin))
        NotificationEntry.command(row),
      for (final row in state.garage.records('fenceEvents', state.vin))
        NotificationEntry.vehicle(row, source: 'fence'),
      for (final row in state.garage.records('notices', state.vin))
        NotificationEntry.vehicle(row, source: 'notice'),
      for (final row in remote) NotificationEntry.vehicle(row),
    ];
    final unique = <String, NotificationEntry>{
      for (final row in rows) row.id: row,
    };
    return unique.values.toList()..sort(
      (a, b) => (b.time?.millisecondsSinceEpoch ?? 0).compareTo(
        a.time?.millisecondsSinceEpoch ?? 0,
      ),
    );
  }

  bool unread(NotificationEntry entry) =>
      !state.garage.notificationRead(state.vin, entry.id, entry.revision);

  Future<void> markRead(
    List<NotificationEntry> rows, {
    bool all = false,
  }) async {
    final requestedScope = scope;
    final epoch = readEpoch;
    setState(() => readOperations++);
    try {
      await state.garage.markNotificationsRead(state.vin, {
        for (final row in rows) row.id: row.revision,
      });
      if (mounted &&
          epoch == readEpoch &&
          requestedScope == currentScope &&
          all) {
        toast(context, '已全部标为已读', success: true);
      }
    } catch (_) {
      if (mounted && epoch == readEpoch && requestedScope == currentScope) {
        toast(context, '已读状态未保存，请重试', success: false);
      }
    } finally {
      if (mounted && epoch == readEpoch && requestedScope == currentScope) {
        setState(() => readOperations--);
      }
    }
  }

  @override
  void dispose() {
    generation++;
    state.removeListener(changed);
    super.dispose();
  }

  String day(DateTime? time) {
    if (time == null) return '时间未知';
    final now = DateTime.now();
    final date = DateTime(time.year, time.month, time.day);
    final today = DateTime(now.year, now.month, now.day);
    if (date == today) return '今天';
    if (date == today.subtract(const Duration(days: 1))) return '昨天';
    return time.year == now.year
        ? '${time.month} 月 ${time.day} 日'
        : '${time.year} 年 ${time.month} 月 ${time.day} 日';
  }

  String timeLabel(DateTime? time) => time == null
      ? '时间待同步'
      : '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final rows = entries;
    final unreadRows = rows.where(unread).toList();
    final visible = rows
        .where(
          (r) =>
              filter == 0 ||
              (filter == 1
                  ? r.kind == NotificationKind.control
                  : r.kind == NotificationKind.vehicle),
        )
        .toList();
    final groups = <String, List<NotificationEntry>>{};
    for (final row in visible) {
      (groups[day(row.time)] ??= []).add(row);
    }
    return AppPage(
      title: '通知中心',
      actions: [
        TextButton(
          onPressed: unreadRows.isEmpty || saving
              ? null
              : () => markRead(unreadRows, all: true),
          child: Text('全部已读', style: type(13)),
        ),
        const SizedBox(width: 8),
      ],
      child: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 26),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${state.selected?['seriesName'] ?? '我的车辆'}',
                    style: type(12, color: mutedOf(context)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 10),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    unreadRows.isEmpty ? '全部已读' : '${unreadRows.length} 条未读',
                    style: type(12, color: mutedOf(context)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            _filters(unreadRows.length),
            const SizedBox(height: 24),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  children: [
                    Icon(
                      Icons.cloud_off_outlined,
                      size: 17,
                      color: mutedOf(context),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        error!,
                        style: type(12, color: mutedOf(context)),
                      ),
                    ),
                    TextButton(
                      onPressed: loading ? null : () => load(),
                      child: const Text('重试'),
                    ),
                  ],
                ),
              ),
            if (visible.isEmpty && !loading)
              EmptyView(
                filter == 1
                    ? '暂无车控记录'
                    : filter == 2
                    ? '暂无车辆提醒'
                    : '暂无通知',
                filter == 1 ? '车控指令的下发与执行结果会显示在这里。' : '有新消息时会在这里通知你。',
                icon: Icons.notifications_none_rounded,
              ),
            for (final group in groups.entries) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 0, 2, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        group.key,
                        style: type(14, weight: FontWeight.w600),
                      ),
                    ),
                    if (group.key == '今天' || group.key == '昨天')
                      Text(
                        '${group.value.first.time!.month} 月 ${group.value.first.time!.day} 日',
                        style: type(11, color: mutedOf(context)),
                      ),
                  ],
                ),
              ),
              Material(
                color: Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xff191b21)
                    : Colors.white,
                borderRadius: BorderRadius.circular(22),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (final entry in group.value) ...[
                      if (entry != group.value.first)
                        Padding(
                          padding: const EdgeInsets.only(left: 64, right: 16),
                          child: Divider(
                            height: 1,
                            thickness: .5,
                            color: Theme.of(context).colorScheme.outlineVariant,
                          ),
                        ),
                      _row(entry),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
            if (loading)
              const Padding(
                padding: EdgeInsets.all(14),
                child: Center(
                  child: SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
            if (hasMore && !loading)
              TextButton(
                onPressed: () => load(more: true),
                child: const Text('加载更多车辆消息'),
              ),
            if (visible.isNotEmpty && !loading && !hasMore)
              Center(
                child: Text(
                  error == null ? '已显示当前已同步的通知' : '下拉重试同步车辆消息',
                  style: type(11, color: mutedOf(context)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _filters(int count) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(15),
    ),
    child: Row(
      children: [
        for (final item in const {0: '全部', 1: '车控结果', 2: '车辆提醒'}.entries)
          Expanded(
            child: Semantics(
              selected: filter == item.key,
              button: true,
              child: Material(
                color: filter == item.key
                    ? Theme.of(context).colorScheme.surfaceContainerLow
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(11),
                child: InkWell(
                  borderRadius: BorderRadius.circular(11),
                  onTap: () => setState(() {
                    filter = item.key;
                    expanded = null;
                  }),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 13,
                      horizontal: 3,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            item.value,
                            style: type(
                              13,
                              color: filter == item.key
                                  ? Theme.of(context).colorScheme.onSurface
                                  : mutedOf(context),
                              weight: FontWeight.w500,
                            ),
                          ),
                        ),
                        if (item.key == 0 && count > 0) ...[
                          const SizedBox(width: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.primary.withValues(alpha: .12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '$count',
                              style: type(
                                10,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Color tone(NotificationEntry row) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return switch (row.outcome) {
      NotificationOutcome.success =>
        dark ? const Color(0xff79c9b0) : const Color(0xff246b58),
      NotificationOutcome.failure || NotificationOutcome.unknown =>
        dark ? const Color(0xffe5b57b) : const Color(0xff986018),
      NotificationOutcome.pending => Theme.of(context).colorScheme.primary,
      _ => mutedOf(context),
    };
  }

  IconData icon(NotificationEntry row) => switch (row.outcome) {
    NotificationOutcome.failure ||
    NotificationOutcome.unknown => Icons.error_outline_rounded,
    NotificationOutcome.pending => Icons.schedule_rounded,
    _ =>
      row.title.contains('锁')
          ? Icons.lock_outline_rounded
          : row.title.contains('窗')
          ? Icons.window_outlined
          : row.id.startsWith('fence:')
          ? Icons.radar_rounded
          : row.title.contains('油')
          ? Icons.local_gas_station_outlined
          : Icons.notifications_none_rounded,
  };

  Widget _row(NotificationEntry row) {
    final open = expanded == row.id;
    final color = tone(row);
    void toggle() {
      setState(() => expanded = open ? null : row.id);
      if (unread(row)) unawaited(markRead([row]));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          expanded: open,
          onTap: toggle,
          label:
              '${row.title}，${row.status}，${unread(row) ? '未读，' : ''}${row.description}，${timeLabel(row.time)}',
          excludeSemantics: true,
          child: InkWell(
            onTap: toggle,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: .10),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon(row), size: 22, color: color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Expanded(
                              child: Text.rich(
                                key: ValueKey('title-${row.id}'),
                                TextSpan(
                                  children: [
                                    TextSpan(text: row.title),
                                    if (unread(row))
                                      WidgetSpan(
                                        alignment: PlaceholderAlignment.middle,
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                            left: 6,
                                          ),
                                          child: Container(
                                            width: 5,
                                            height: 5,
                                            decoration: BoxDecoration(
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.primary,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                style: type(15, weight: FontWeight.w500),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              row.status,
                              key: ValueKey('status-${row.id}'),
                              style: type(11, color: color),
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Text(
                          row.description,
                          maxLines: open ? null : 2,
                          overflow: open ? null : TextOverflow.ellipsis,
                          style: type(
                            12,
                            color: mutedOf(context),
                          ).copyWith(height: 1.5),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          timeLabel(row.time),
                          style: type(11, color: mutedOf(context)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.fromLTRB(64, 0, 16, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.kind == NotificationKind.control ? '车辆返回的结果' : '消息详情',
                  style: type(12, weight: FontWeight.w500),
                ),
                const SizedBox(height: 8),
                Text(
                  row.description,
                  style: type(
                    12,
                    color: mutedOf(context),
                  ).copyWith(height: 1.6),
                ),
                if (row.kind == NotificationKind.control) ...[
                  const SizedBox(height: 12),
                  Text(
                    '发起时间：${row.time == null ? '待同步' : displayTime(row.time!.toIso8601String())}',
                    style: type(11, color: mutedOf(context)),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.circle, size: 5, color: color),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(row.status, style: type(12, color: color)),
                      ),
                    ],
                  ),
                  if (row.resultCode != null && row.resultCode!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      '结果码 ${row.resultCode}',
                      style: type(11, color: mutedOf(context)),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text(
                    row.outcome == NotificationOutcome.success
                        ? '此消息记录当次执行结果，当前车况以最新同步为准。'
                        : '请先核对实际车况，再决定是否重新操作。',
                    style: type(
                      11,
                      color: mutedOf(context),
                    ).copyWith(height: 1.5),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
