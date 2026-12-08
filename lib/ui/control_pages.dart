import 'package:material_ui/material_ui.dart';
import '../services/control_service.dart';
import '../models/app_state.dart';
import '../models/control_command.dart';
import 'components.dart';
import 'control_feedback.dart';
import 'design.dart';
import 'seat_page.dart';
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
  Widget _grid(BuildContext c, List<(String, IconData, VoidCallback)> rows) =>
      GridView(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          mainAxisExtent: 48 + MediaQuery.textScalerOf(c).scale(38),
        ),
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (final r in rows)
            SoftCard(
              padding: EdgeInsets.zero,
              child: InkWell(
                onTap: state.remoteBlocked && r.$1 == '座舱通风' ? null : r.$3,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      IconBadge(r.$2, size: 44),
                      const SizedBox(width: 12),
                      Expanded(child: Text(r.$1, style: type(14))),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
}

class FindCarPage extends StatelessWidget {
  final AppState state;
  const FindCarPage({super.key, required this.state});
  @override
  Widget build(BuildContext c) =>
      StateView(state: state, builder: (c) => _page(c));
  Widget _page(BuildContext c) => AppPage(
    title: '寻车',
    child: ListView(
      padding: const EdgeInsets.all(22),
      children: [
        Image.asset('assets/images/car.png', height: 190),
        Text('让爱车回应你', style: type(26, weight: FontWeight.w500)),
        const SizedBox(height: 10),
        Text('在车辆附近听声音或看灯光找到它', style: type(13, color: mutedOf(c))),
        const SizedBox(height: 26),
        for (final e in {
          'light-flash': ('闪灯', Icons.highlight_outlined),
          'horn': ('鸣笛', Icons.volume_up_outlined),
          'horn-light-flash': ('鸣笛并闪灯', Icons.campaign_outlined),
        }.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SoftCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 9,
                ),
                leading: IconBadge(e.value.$2),
                title: Text(e.value.$1),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: state.remoteBlocked
                    ? null
                    : () => runControl(c, state, ControlCommand.find(e.key)),
              ),
            ),
          ),
      ],
    ),
  );
}

class WindowsPage extends StatefulWidget {
  final AppState state;
  const WindowsPage({super.key, required this.state});
  @override
  State<WindowsPage> createState() => _WindowsState();
}

class _WindowsState extends State<WindowsPage> {
  String target = 'window';
  AppState get state => widget.state;
  String window(String key) {
    final v = double.tryParse('${state.status['climateStatus']?[key]}');
    if (v == null || !v.isFinite || v < 0 || v > 100) return '未知';
    return v == 0 ? '已关闭' : '已开启';
  }

  @override
  Widget build(BuildContext c) => AppPage(
    title: '门窗调整',
    actions: [
      IconButton(
        tooltip: '刷新车况',
        onPressed: state.busy ? null : () => state.reload(renew: true),
        icon: const Icon(Icons.refresh_rounded),
      ),
    ],
    child: StateView(
      state: state,
      builder: (c) {
        final options = {
          'window': '全部车窗',
          'ventilate': '微开通风',
          'sunroof': '天窗',
          'sunshade': '遮阳帘',
        };
        final cmd = ControlCommand.window(target, true);
        final allowed =
            state.loggedIn &&
            !state.busy &&
            !state.remoteBlocked &&
            state.supported(cmd.capabilities);
        final color = Theme.of(c).colorScheme;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
          children: [
            SizedBox(height: 205, child: CarView(CarLook.of(state))),
            Row(
              children: [
                Text('门窗状态', style: type(18, weight: FontWeight.w600)),
                const Spacer(),
                Text(state.updateTime, style: type(11, color: mutedOf(c))),
              ],
            ),
            const SizedBox(height: 16),
            SoftCard(
              child: Column(
                children: [
                  for (final pair in [
                    [('winPosDriver', '主驾'), ('winPosPassenger', '副驾')],
                    [('winPosDriverRear', '左后'), ('winPosPassengerRear', '右后')],
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          for (final e in pair)
                            Expanded(
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.window_outlined,
                                    size: 23,
                                    color: window(e.$1) == '已开启'
                                        ? color.primary
                                        : color.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          e.$2,
                                          style: type(13, color: mutedOf(c)),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          window(e.$1),
                                          style: type(
                                            14,
                                            weight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  Divider(color: color.outlineVariant),
                  InfoRow(
                    '后备厢',
                    openState(
                      state.status['drivingSafetyStatus']?['trunkOpenStatus'],
                    ),
                    icon: Icons.inventory_2_outlined,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 26),
            Text('调整开合', style: type(18, weight: FontWeight.w600)),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in options.entries)
                  ChoiceChip(
                    label: Text(e.value),
                    selected: target == e.key,
                    onSelected: (_) => setState(() => target = e.key),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            SoftCard(
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(
                        target == 'sunroof'
                            ? Icons.wb_sunny_outlined
                            : Icons.window_outlined,
                        color: color.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          options[target]!,
                          style: type(17, weight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: allowed
                              ? () => runControl(
                                  c,
                                  state,
                                  ControlCommand.window(target, false),
                                )
                              : null,
                          child: const Text('关闭'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: allowed
                              ? () => runControl(
                                  c,
                                  state,
                                  ControlCommand.window(target, true),
                                )
                              : null,
                          child: Text(target == 'ventilate' ? '微开' : '打开'),
                        ),
                      ),
                    ],
                  ),
                  if (!allowed)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        state.capability.isEmpty ? '车况同步后可操作' : '当前车辆暂不支持此操作',
                        style: type(12, color: mutedOf(c)),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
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
