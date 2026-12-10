import 'package:material_ui/material_ui.dart';
import '../services/control_service.dart';
import '../models/app_state.dart';
import '../models/control_command.dart';
import 'components.dart';
import 'window_scene.dart';
import 'control_feedback.dart';
import 'design.dart';
import 'seat_page.dart';
import 'xray_view.dart';
import 'climate_page.dart';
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
        carFlash.value++;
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
        padding: const EdgeInsets.all(20),
        children: [
          _section('门锁与开合'),
          _grid(c, [
            (
              '门窗状态',
              Icons.window_rounded,
              () => pushPage(c, WindowsPage(state: state)),
            ),
            (
              '车辆资料',
              Icons.directions_car_outlined,
              () => pushPage(c, VehicleDetailsPage(state: state)),
            ),
          ]),
          _section('舒适与寻车'),
          _grid(c, [
            (
              '空调',
              Icons.ac_unit_rounded,
              () => pushPage(c, ClimatePage(state: state)),
            ),
            (
              '座椅',
              Icons.airline_seat_recline_extra_rounded,
              () => pushPage(c, SeatPage(state: state)),
            ),
            (
              '座舱通风',
              Icons.air_rounded,
              () => runControl(c, state, ControlCommand.ventilation(true)),
            ),
            (
              '寻车',
              Icons.campaign_outlined,
              () => pushPage(c, FindCarPage(state: state)),
            ),
            (
              '车辆健康',
              Icons.monitor_heart_outlined,
              () => pushPage(c, HealthPage(state: state)),
            ),
          ]),
          const SizedBox(height: 22),
          const SizedBox.shrink(),
        ],
      ),
    ),
  );
  Widget _section(String s) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 13),
    child: Text(s, style: type(15, weight: FontWeight.w500)),
  );
  String? _detail(String name) => switch (name) {
    '门窗状态' =>
      openParts(state).isEmpty ? null : '${openParts(state).join('、')}未关闭',
    '空调' =>
      state.value('climateStatus', 'interiorTemp') == '—'
          ? null
          : '车内 ${state.value('climateStatus', 'interiorTemp')}°',
    '座椅' => '加热 · 通风',
    '座舱通风' => '快速换气',
    '寻车' => '闪灯 · 鸣笛',
    '车辆健康' => '胎压 · 保养',
    '车辆资料' => state.plate,
    _ => null,
  };
  Widget _grid(BuildContext c, List<(String, IconData, VoidCallback)> rows) {
    Widget tile((String, IconData, VoidCallback) r) {
      final off = state.remoteBlocked && r.$1 == '座舱通风';
      final detail = _detail(r.$1);
      return Opacity(
        opacity: off ? .4 : 1,
        child: PressScale(
          enabled: !off,
          child: SoftCard(
            padding: EdgeInsets.zero,
            child: InkWell(
              onTap: off ? null : r.$3,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconBadge(r.$2, size: 44),
                    const SizedBox(height: 18),
                    Text(r.$1, style: type(16, weight: FontWeight.w600)),
                    if (detail != null) ...[
                      const SizedBox(height: 5),
                      Text(detail, style: type(12, color: mutedOf(c))),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        for (var i = 0; i < rows.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: tile(rows[i])),
                  if (i + 1 < rows.length) ...[
                    const SizedBox(width: 12),
                    Expanded(child: tile(rows[i + 1])),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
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

  Color get xrayTint => xrayTintOf(context);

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
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 44),
              child: CarTurntable(zoom: 1.22),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text('让爱车回应你', style: type(26, weight: FontWeight.w600)),
        const SizedBox(height: 8),
        Text(
          '走到车辆附近，用灯光或声音找到它',
          style: type(14, color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            for (final (i, e) in const [
              ('light-flash', '闪灯', Icons.highlight_outlined),
              ('horn', '鸣笛', Icons.volume_up_outlined),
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
                                style: type(15, weight: FontWeight.w500),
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
    'window': ('全部车窗', Icons.window_outlined),
    'ventilate': ('微开通风', Icons.air_rounded),
    'sunroof': ('天窗', Icons.wb_sunny_outlined),
    'sunshade': ('遮阳帘', Icons.curtains_outlined),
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
                  child: WindowScene(positions: positions),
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
                                  Icon(
                                    e.value.$2,
                                    size: 24,
                                    color: target == e.key
                                        ? xrayTint
                                        : colors.onSurfaceVariant,
                                  ),
                                  const SizedBox(height: 8),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(e.value.$1, style: type(13)),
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
                        options[target]!.$1,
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

class CommandHistoryPage extends StatelessWidget {
  final AppState state;
  const CommandHistoryPage({super.key, required this.state});
  @override
  Widget build(BuildContext c) => AppPage(
    title: '指令记录',
    child: StateView(
      state: state,
      builder: (c) {
        final list = state.garage.records('commands', state.vin);
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (list.isEmpty) const EmptyView('暂无车控记录', '发送过的指令及其结果会保存在本机'),
            for (final row in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SoftCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${row['title']}',
                        style: type(17, weight: FontWeight.w500),
                      ),
                      const SizedBox(height: 8),
                      InfoRow(displayTime(row['time']), '${row['stage']}'),
                      Text(
                        '${row['detail']}',
                        style: type(12, color: mutedOf(c)),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}
