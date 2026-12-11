import 'package:material_ui/material_ui.dart';
import '../services/control_service.dart';
import '../models/app_state.dart';
import '../models/control_command.dart';
import 'components.dart';
import 'window_scene.dart';
import 'window_control_icon.dart';
import 'control_feedback.dart';
import 'design.dart';
import 'xray_view.dart';
import 'car_view.dart';
import 'vehicle_pages.dart';

/// Recent live report of a stationary car. Otherwise a gesture still needs the
/// confirmation dialog.
bool freshlyParked(AppState state) {
  final at = state.fetchedAt;
  return !state.busy &&
      !state.cached &&
      state.error == null &&
      at != null &&
      DateTime.now().difference(at) < const Duration(minutes: 2) &&
      double.tryParse('${state.status['basic']?['speed']}') == 0;
}

/// Returns true only when the vehicle confirmed execution.
Future<bool> runControl(
  BuildContext c,
  AppState state,
  ControlCommand command, {
  // Only for gestures that are themselves a deliberate confirmation.
  bool confirmed = false,
}) async {
  void notice(String text) => TopNotice.show(c, text, success: false);
  if (state.controlBusy) {
    if (state.controlJob?.startsWith('confirm:') == true) {
      return false;
    }
    notice('正在处理其他操作，请稍候');
    return false;
  }
  if (state.selected == null) {
    notice('请先选择车辆');
    return false;
  }
  if (!state.loggedIn) {
    notice('请先登录');
    return false;
  }
  if (state.selected?['ownerFlag'] != true) {
    notice('暂无此车辆的控制权限');
    return false;
  }
  if (!state.supported(command.capabilities)) {
    notice(state.capability.isEmpty ? '车况加载中，请稍后重试' : '当前车辆不支持此操作');
    return false;
  }
  if (state.isDriving) {
    notice('车辆行驶中，暂不可操作');
    return false;
  }
  final car = Map<String, dynamic>.from(state.selected!);
  final scope = state.garage.accountKey;
  final reservation = 'confirm:${state.client.nonce()}';
  state.controlJob = reservation;
  final bool accepted;
  try {
    accepted =
        (confirmed && freshlyParked(state)) ||
        await confirmVehicleControl(
          c,
          command,
          vehicle: '${car['seriesName'] ?? '我的爱车'}',
          plate: state.plate,
          changes: state,
          stillValid: () =>
              state.loggedIn &&
              scope == state.garage.accountKey &&
              state.vin == car['vin'] &&
              !state.isDriving,
        );
  } finally {
    if (state.controlJob == reservation) {
      state.controlJob = null;
    }
  }
  if (!accepted || !c.mounted) {
    return false;
  }
  if (!state.loggedIn ||
      scope != state.garage.accountKey ||
      state.vin != car['vin']) {
    TopNotice.show(c, '车辆或账号已变更，请重试');
    return false;
  }
  if (state.controlBusy) {
    notice('正在处理其他操作，请稍候');
    return false;
  }
  if (state.selected?['ownerFlag'] != true ||
      !state.supported(command.capabilities)) {
    notice('车辆权限已变更，请刷新后重试');
    return false;
  }
  if (state.isDriving) {
    notice('车辆行驶中，暂不可操作');
    return false;
  }
  final job = CommandJob(
    client: state.client,
    store: state.garage,
    car: car,
    command: command,
    stillValid: () => state.vin == car['vin'],
    canSubmit: () =>
        state.loggedIn &&
        scope == state.garage.accountKey &&
        state.vin == car['vin'] &&
        !state.isDriving &&
        state.selected?['ownerFlag'] == true &&
        state.supported(command.capabilities),
  );
  final id = '${job.created.microsecondsSinceEpoch}';
  state.controlJob = id;
  final navigator = Navigator.of(c, rootNavigator: true);
  final route = controlLoadingRoute(c, title: command.title);
  void closeLoading() {
    final nav = route.navigator;
    if (nav != null && nav.mounted && route.isActive) {
      nav.removeRoute(route);
    }
  }

  void authChanged() {
    if (!state.loggedIn ||
        scope != state.garage.accountKey ||
        state.vin != car['vin']) {
      closeLoading();
      TopNotice.clear();
    }
  }

  state.addListener(authChanged);
  navigator.push(route);
  try {
    await job.start();
  } finally {
    state.removeListener(authChanged);
    closeLoading();
    if (state.controlJob == id) {
      state.controlJob = null;
    }
  }
  final done = job.stage == '执行成功';
  if (c.mounted &&
      state.loggedIn &&
      scope == state.garage.accountKey &&
      state.vin == car['vin']) {
    if (job.stage == '执行成功') {
      if (command.id.startsWith('find') && command.id.contains('light')) {
        carFlash.value = (vin: state.vin, at: DateTime.now());
      }
      TopNotice.show(c, '${command.title}成功', success: true);
    } else if (job.stage == '已取消') {
      TopNotice.show(c, job.detail, success: false);
    } else if (job.stage == '执行失败') {
      TopNotice.show(c, '${command.title}失败，请稍后重试', success: false);
    } else {
      TopNotice.show(c, '结果暂未确认，请刷新车况');
    }
  }
  job.dispose();
  if (state.loggedIn && state.vin == car['vin']) {
    await state.reload();
  }
  return done;
}

class ControlsPage extends StatelessWidget {
  final AppState state;
  const ControlsPage({super.key, required this.state});
  @override
  Widget build(BuildContext c) => AppPage(
    title: '全部车控',
    actions: [
      IconButton(
        tooltip: '指令记录',
        onPressed: () => pushPage(c, CommandHistoryPage(state: state)),
        icon: const Icon(Icons.history_rounded),
      ),
    ],
    child: StateView(
      state: state,
      builder: (c) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in [
                  (
                    '门窗',
                    Icons.window_outlined,
                    openParts(state).isEmpty
                        ? '车窗 · 天窗 · 遮阳帘'
                        : '${openParts(state).join('、')}未关闭',
                    WindowsPage(state: state) as Widget,
                  ),
                  (
                    '车辆健康',
                    Icons.monitor_heart_outlined,
                    '胎压 · 电瓶 · 保养',
                    HealthPage(state: state) as Widget,
                  ),
                ])
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: item.$1 == '门窗' ? 6 : 0,
                        left: item.$1 == '车辆健康' ? 6 : 0,
                      ),
                      child: SoftCard(
                        padding: EdgeInsets.zero,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(22),
                          onTap: () => pushPage(c, item.$4),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    IconBadge(item.$2, size: 44),
                                    const Spacer(),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      size: 18,
                                      color: mutedOf(c),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 18),
                                Text(
                                  item.$1,
                                  style: type(17, weight: FontWeight.w500),
                                ),
                                const SizedBox(height: 7),
                                Text(
                                  item.$3,
                                  style: type(
                                    11,
                                    color: mutedOf(c),
                                  ).copyWith(height: 1.5),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class FindCarPage extends StatelessWidget {
  final AppState state;
  const FindCarPage({super.key, required this.state});
  @override
  Widget build(BuildContext c) => StateView(
    state: state,
    builder: (c) => AppPage(
      title: '寻车',
      child: _FindCarBody(state: state),
    ),
  );
}

class _FindCarBody extends StatefulWidget {
  final AppState state;
  const _FindCarBody({required this.state});
  @override
  State<_FindCarBody> createState() => _FindCarState();
}

class _FindCarState extends State<_FindCarBody>
    with SingleTickerProviderStateMixin {
  late final pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  AppState get state => widget.state;
  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }

  Color get xrayTint => Theme.of(context).colorScheme.primary;

  Future<void> call(String type) async {
    final done = await runControl(context, state, ControlCommand.find(type));
    // The waves mean the car really answered.
    if (done && mounted && !MediaQuery.disableAnimationsOf(context)) {
      pulse.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext c) {
    final colors = Theme.of(c).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
      children: [
        Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              left: -20,
              right: -20,
              child: AnimatedBuilder(
                animation: pulse,
                builder: (_, _) =>
                    CustomPaint(painter: RadarPainter(xrayTint, pulse.value)),
              ),
            ),
            SizedBox(
              height: (MediaQuery.sizeOf(c).height * .32).clamp(180.0, 280.0),
              child: CarView(CarLook.of(state), flashVin: state.vin),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text('寻车方式', style: type(18, weight: FontWeight.w600)),
        const SizedBox(height: 14),
        Row(
          children: [
            for (final (i, e) in const [
              ('light-flash', '闪灯寻车', Icons.highlight_outlined),
              ('horn', '鸣笛寻车', Icons.volume_up_outlined),
              ('horn-light-flash', '鸣笛闪灯', Icons.campaign_outlined),
            ].indexed) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: Opacity(
                  opacity: state.remoteBlocked ? .4 : 1,
                  child: PressScale(
                    enabled: !state.remoteBlocked,
                    child: SoftCard(
                      padding: EdgeInsets.zero,
                      child: InkWell(
                        onTap: state.remoteBlocked ? null : () => call(e.$1),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: Column(
                            children: [
                              Icon(e.$3, size: 30, color: xrayTint),
                              const SizedBox(height: 12),
                              Text(
                                e.$2,
                                style: type(13, weight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        SoftCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.location_on_outlined, color: xrayTint),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.garage.preference('maskLocation')
                          ? '位置已隐藏'
                          : state.address,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: type(15, weight: FontWeight.w500),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '车辆上报 ${state.updateTime}',
                      style: type(12, color: colors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class WindowsPage extends StatelessWidget {
  final AppState state;
  const WindowsPage({super.key, required this.state});
  @override
  Widget build(BuildContext c) => AppPage(
    title: '门窗',
    actions: [
      StateView(
        state: state,
        builder: (c) => IconButton(
          tooltip: '刷新车况',
          onPressed: state.busy ? null : () => state.reload(renew: true),
          icon: const Icon(Icons.refresh_rounded),
        ),
      ),
    ],
    child: StateView(
      state: state,
      builder: (c) => _WindowsBody(state: state),
    ),
  );
}

class _WindowsBody extends StatefulWidget {
  final AppState state;
  const _WindowsBody({required this.state});
  @override
  State<_WindowsBody> createState() => _WindowsState();
}

class _WindowsState extends State<_WindowsBody> {
  String target = 'window';
  AppState get state => widget.state;
  Color get xrayTint => xrayTintOf(context);
  static const options = {
    'window': '全部车窗',
    'ventilate': '微开通风',
    'sunroof': '天窗',
    'sunshade': '遮阳帘',
  };

  /// Null when the car has not reported a usable position.
  double? position(String key) {
    final g = state.status['climateStatus'];
    final v = double.tryParse('${g is Map ? g[key] : null}');
    return v == null || !v.isFinite || v < 0 || v > 100 ? null : v;
  }

  @override
  Widget build(BuildContext c) {
    final colors = Theme.of(c).colorScheme;
    final positions = {for (final w in windowSeats) w.$1: position(w.$1)};
    final anyOpen = positions.values.any((v) => v != null && v > 0);
    final allKnown = positions.values.every((v) => v != null);
    final closeFirst = (target == 'window' || target == 'ventilate') && anyOpen;
    final allowed =
        state.loggedIn &&
        !state.busy &&
        !state.remoteBlocked &&
        state.supported(ControlCommand.window(target, true).capabilities);
    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (c, box) {
          final scale = MediaQuery.textScalerOf(c).scale(14) / 14;
          final stage = (box.maxHeight - 260 * scale).clamp(150.0, 560.0);
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: stage,
                  child: WindowScene(
                    positions: positions,
                    paint: CarLook.of(state).paint,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (final (i, e) in options.entries.indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: target == e.key,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(() => target = e.key),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                vertical: 14,
                                horizontal: 4,
                              ),
                              decoration: premiumSurface(
                                c,
                                radius: 18,
                                accent: target == e.key ? xrayTint : null,
                              ),
                              child: Column(
                                children: [
                                  WindowControlIcon(
                                    target: e.key,
                                    color: target == e.key
                                        ? xrayTint
                                        : colors.onSurfaceVariant,
                                  ),
                                  const SizedBox(height: 8),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(e.value, style: type(13)),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        options[target]!,
                        style: type(18, weight: FontWeight.w600),
                      ),
                      if (target == 'window' || target == 'ventilate') ...[
                        const SizedBox(height: 4),
                        Text(
                          anyOpen
                              ? '已有车窗未关闭'
                              : allKnown
                              ? '车窗已全部关闭'
                              : '车窗状态待同步',
                          style: type(12, color: colors.onSurfaceVariant),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          for (final on in [false, true]) ...[
                            if (on) const SizedBox(width: 12),
                            Expanded(
                              child:
                                  (on != closeFirst
                                  ? FilledButton.new
                                  : OutlinedButton.new)(
                                    onPressed: allowed
                                        ? () => runControl(
                                            context,
                                            state,
                                            ControlCommand.window(target, on),
                                          )
                                        : null,
                                    child: Text(
                                      !on
                                          ? '关闭'
                                          : target == 'ventilate'
                                          ? '微开'
                                          : '打开',
                                    ),
                                  ),
                            ),
                          ],
                        ],
                      ),
                      if (!allowed)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            state.isDriving
                                ? '车辆行驶中，暂不可操作'
                                : state.capability.isEmpty
                                ? '车况同步后可操作'
                                : state.busy || state.controlBusy
                                ? '正在同步，请稍候'
                                : '当前车辆暂不支持此操作',
                            style: type(12, color: colors.onSurfaceVariant),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

String openState(dynamic v) => '$v' == '0'
    ? '关闭'
    : '$v' == '1'
    ? '打开'
    : '暂无有效数据';

class CommandHistoryPage extends StatefulWidget {
  final AppState state;
  const CommandHistoryPage({super.key, required this.state});
  @override
  State<CommandHistoryPage> createState() => _CommandHistoryState();
}

class _CommandHistoryState extends State<CommandHistoryPage> {
  int filter = 0;
  @override
  Widget build(BuildContext c) => AppPage(
    title: '指令记录',
    child: StateView(
      state: widget.state,
      builder: (c) {
        final records = widget.state.garage.records(
          'commands',
          widget.state.vin,
        );
        final rows =
            records
                .where(
                  (r) =>
                      filter == 0 ||
                      (filter == 1
                          ? r['stage'] == '执行成功'
                          : r['stage'] != '执行成功'),
                )
                .toList()
              ..sort(
                (a, b) => '${b['time'] ?? ''}'.compareTo('${a['time'] ?? ''}'),
              );
        String? date;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Row(
              children: [
                for (final entry in const {
                  0: '全部',
                  1: '成功',
                  2: '未完成',
                }.entries) ...[
                  if (entry.key > 0) const SizedBox(width: 6),
                  Expanded(
                    child: Semantics(
                      selected: filter == entry.key,
                      button: true,
                      child: Material(
                        color: filter == entry.key
                            ? Theme.of(
                                c,
                              ).colorScheme.primary.withValues(alpha: .12)
                            : Theme.of(
                                c,
                              ).colorScheme.onSurface.withValues(alpha: .04),
                        borderRadius: BorderRadius.circular(13),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(13),
                          onTap: () => setState(() => filter = entry.key),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Text(
                              entry.value,
                              textAlign: TextAlign.center,
                              style: type(
                                14,
                                weight: filter == entry.key
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: filter == entry.key
                                    ? Theme.of(c).colorScheme.primary
                                    : mutedOf(c),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 20),
            if (rows.isEmpty) EmptyView(filter == 0 ? '暂无车控记录' : '暂无此类记录', ''),
            for (final r in rows) ...[
              if (date != _day(r['time']))
                Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 8),
                  child: Row(
                    children: [
                      Text(
                        date = _day(r['time']),
                        style: type(13, color: mutedOf(c)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Divider(
                          thickness: .5,
                          color: Theme.of(c).colorScheme.outlineVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _details(c, r),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    child: Row(
                      children: [
                        if ('${r['title']}'.contains('窗'))
                          WindowControlIcon(
                            target: 'window',
                            color: Theme.of(c).colorScheme.onSurface,
                          )
                        else
                          Icon(
                            _icon('${r['title']}'),
                            size: 25,
                            color: Theme.of(c).colorScheme.onSurface,
                          ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${r['title'] ?? '车辆指令'}',
                                style: type(16, weight: FontWeight.w500),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                _time(r['time']),
                                style: type(12, color: mutedOf(c)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 138),
                          child: _status(c, '${r['stage'] ?? '结果待确认'}'),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: mutedOf(c),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Divider(
                height: 1,
                thickness: .5,
                color: Theme.of(c).colorScheme.outlineVariant,
              ),
            ],
          ],
        );
      },
    ),
  );
  String _day(dynamic value) {
    final t = DateTime.tryParse('$value')?.toLocal();
    if (t == null) return '时间未知';
    final now = DateTime.now();
    final day = DateTime(t.year, t.month, t.day),
        today = DateTime(now.year, now.month, now.day);
    if (day == today) return '今天';
    if (day == today.subtract(const Duration(days: 1))) return '昨天';
    return '${t.year}.${t.month.toString().padLeft(2, '0')}.${t.day.toString().padLeft(2, '0')}';
  }

  IconData _icon(String title) => title.contains('空调')
      ? Icons.ac_unit_rounded
      : title.contains('寻车') || title.contains('闪灯')
      ? Icons.campaign_outlined
      : title.contains('座椅')
      ? Icons.airline_seat_recline_extra_rounded
      : title.contains('窗') || title.contains('帘')
      ? Icons.window_outlined
      : Icons.lock_outline_rounded;
  String _time(dynamic value) {
    final t = DateTime.tryParse('$value')?.toLocal();
    return t == null
        ? '时间未知'
        : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  Widget _status(BuildContext c, String stage) {
    final dark = Theme.of(c).brightness == Brightness.dark;
    final success = stage == '执行成功', failure = stage == '执行失败';
    final color = success
        ? (dark ? const Color(0xff6ad4a3) : const Color(0xff27805a))
        : failure
        ? Theme.of(c).colorScheme.error
        : (dark ? const Color(0xffe8bc69) : const Color(0xff946518));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: dark ? .16 : .09),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            success
                ? Icons.check_rounded
                : failure
                ? Icons.cancel_outlined
                : Icons.schedule_rounded,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(stage, style: type(12, color: color)),
          ),
        ],
      ),
    );
  }

  void _details(BuildContext c, Map<String, dynamic> row) {
    final vin = widget.state.vin, scope = widget.state.garage.accountKey;
    showModalBottomSheet(
      context: c,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: StateView(
            state: widget.state,
            builder: (_) =>
                !widget.state.loggedIn ||
                    widget.state.vin != vin ||
                    widget.state.garage.accountKey != scope
                ? const EmptyView('记录已不可用', '请返回查看当前车辆')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${row['title'] ?? '车辆指令'}',
                        style: type(22, weight: FontWeight.w500),
                      ),
                      const SizedBox(height: 18),
                      InfoRow('执行结果', '${row['stage'] ?? '结果待确认'}'),
                      InfoRow('提交时间', displayTime(row['time'])),
                      const SizedBox(height: 14),
                      Text(
                        '${row['detail'] ?? '暂无更多信息'}',
                        style: type(14, color: mutedOf(sheet)),
                      ),
                      const SizedBox(height: 24),
                      OutlinedButton(
                        onPressed: () => Navigator.pop(sheet),
                        child: const Text('关闭'),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
