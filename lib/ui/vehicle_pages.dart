import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../api/features.dart';
import '../models/app_state.dart';
import 'car_view.dart';
import 'components.dart';
import 'design.dart';
import 'health_diagram.dart';
import 'health_model.dart';
import 'vehicle_status.dart';

class VehiclesPage extends StatelessWidget {
  final AppState state;
  const VehiclesPage({super.key, required this.state});
  @override
  Widget build(BuildContext c) => AppPage(
    title: '我的车辆',
    child: StateView(
      state: state,
      builder: (c) => RefreshIndicator(
        onRefresh: () => state.reload(),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (state.cars.isEmpty)
              const EmptyView('账号暂无车辆', '可在吉利官方 App 完成车辆绑定，再回来刷新。'),
            for (final car in state.cars)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: SoftCard(
                  child: Column(
                    children: [
                      SizedBox(
                        height: 150,
                        child: state.vin == car['vin']
                            ? CarView(CarLook.of(state))
                            : CarView(
                                CarLook(
                                  paint: CarLook.paintForVehicle(state, car),
                                ),
                              ),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${car['seriesName'] ?? car['modelName']}',
                          style: type(20, weight: FontWeight.w500),
                        ),
                        subtitle: Text('${car['plateNo'] ?? '—'}'),
                        trailing: state.vin == car['vin']
                            ? const Icon(Icons.check_circle_outline_rounded)
                            : null,
                      ),
                      InfoRow('关系', car['ownerFlag'] == true ? '车主' : '授权车辆'),
                      InfoRow('车身颜色', '${car['colorName'] ?? '—'}'),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () async {
                                await state.selectCar(car);
                                if (c.mounted) {
                                  pushPage(c, VehicleDetailsPage(state: state));
                                }
                              },
                              child: const Text('车辆资料'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton(
                              onPressed: state.busy || state.vin == car['vin']
                                  ? null
                                  : () async {
                                      await state.selectCar(car);
                                      if (c.mounted) {
                                        Navigator.pop(c);
                                      }
                                    },
                              child: Text(
                                state.vin == car['vin'] ? '当前车辆' : '使用这台车',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class VehicleDetailsPage extends StatefulWidget {
  final AppState state;
  const VehicleDetailsPage({super.key, required this.state});
  @override
  State<VehicleDetailsPage> createState() => _VehicleDetailsState();
}

class _VehicleDetailsState extends State<VehicleDetailsPage> {
  bool reveal = false, loading = false;
  int section = 0;
  int request = 0;
  String vehicle = '';
  void changed() {
    if (!mounted || vehicle == widget.state.vin) return;
    vehicle = widget.state.vin;
    request++;
    setState(() {
      details = {};
      reveal = false;
      loading = false;
      loadError = null;
    });
    load();
  }

  @override
  void dispose() {
    request++;
    widget.state.removeListener(changed);
    super.dispose();
  }

  Map<String, dynamic> details = {};
  String? loadError;
  @override
  void initState() {
    super.initState();
    vehicle = widget.state.vin;
    widget.state.addListener(changed);
    load();
  }

  Future<void> load() async {
    final car = widget.state.selected;
    if (car == null || loading) return;
    final id = ++request;
    setState(() {
      loading = true;
      loadError = null;
    });
    try {
      final result = await widget.state.client.vehicleDetails(car);
      if (mounted &&
          id == request &&
          widget.state.loggedIn &&
          widget.state.vin == car['vin']) {
        setState(() => details = result);
      }
    } catch (e) {
      if (mounted && id == request) setState(() => loadError = '$e');
    } finally {
      if (mounted && id == request) setState(() => loading = false);
    }
  }

  Future<void> refresh() async {
    await widget.state.reload(renew: true);
    if (mounted && widget.state.loggedIn) await load();
  }

  String field(String key) {
    final v = details[key] ?? widget.state.selected?[key];
    return v == null || '$v'.trim().isEmpty ? '—' : '$v';
  }

  Widget _profileCard(
    BuildContext c, {
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(14),
  }) => Material(
    color: Theme.of(c).brightness == Brightness.dark
        ? const Color(0xff181a20)
        : Colors.white,
    borderRadius: BorderRadius.circular(14),
    child: Padding(padding: padding, child: child),
  );

  Widget _detailRow(
    BuildContext c,
    IconData icon,
    String title,
    String value, {
    bool divider = true,
  }) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            Icon(icon, size: 21, color: mutedOf(c)),
            const SizedBox(width: 12),
            Text(title, style: type(14)),
            const SizedBox(width: 18),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: type(14, color: mutedOf(c)),
              ),
            ),
          ],
        ),
      ),
      if (divider)
        Divider(
          height: 1,
          thickness: .5,
          color: Theme.of(c).colorScheme.outlineVariant.withValues(alpha: .5),
        ),
    ],
  );

  @override
  Widget build(BuildContext c) => AppPage(
    title: '车辆资料',
    actions: [
      IconButton(
        tooltip: '刷新车辆资料',
        onPressed: loading || widget.state.busy ? null : refresh,
        icon: const Icon(Icons.refresh_rounded),
      ),
    ],
    child: StateView(
      state: widget.state,
      builder: (c) {
        final state = widget.state, car = state.selected ?? {};
        final vin = '${car['vin'] ?? ''}';
        return RefreshIndicator(
          onRefresh: refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
            children: [
              SizedBox(
                height: 170,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      left: -20,
                      right: -20,
                      bottom: -6,
                      height: 92,
                      child: CustomPaint(
                        painter: FloorPainter(
                          dark: Theme.of(c).brightness == Brightness.dark,
                        ),
                      ),
                    ),
                    CarView(CarLook.of(state)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  field('seriesName') == '—'
                      ? field('modelName')
                      : field('seriesName'),
                  style: type(23, weight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      c,
                    ).colorScheme.onSurface.withValues(alpha: .05),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.directions_car_outlined,
                        size: 15,
                        color: mutedOf(c),
                      ),
                      const SizedBox(width: 6),
                      Text(state.plate, style: type(13, color: mutedOf(c))),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  for (final entry in const {
                    0: '资料',
                    1: '状态',
                    2: '轮胎',
                    3: '动力',
                  }.entries)
                    Expanded(
                      child: Semantics(
                        selected: section == entry.key,
                        child: InkWell(
                          onTap: () => setState(() => section = entry.key),
                          child: Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: Text(
                                  entry.value,
                                  style: type(
                                    16,
                                    weight: section == entry.key
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: section == entry.key
                                        ? Theme.of(c).colorScheme.primary
                                        : mutedOf(c),
                                  ),
                                ),
                              ),
                              Container(
                                height: 3,
                                width: 42,
                                decoration: BoxDecoration(
                                  color: section == entry.key
                                      ? Theme.of(c).colorScheme.primary
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              if (section == 0) ...[
                _profileCard(
                  c,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  child: Column(
                    children: [
                      _detailRow(
                        c,
                        Icons.directions_car_outlined,
                        '车型',
                        field('modelName') == '—'
                            ? field('seriesName')
                            : field('modelName'),
                      ),
                      _detailRow(
                        c,
                        Icons.palette_outlined,
                        '车身颜色',
                        field('colorName'),
                      ),
                      _detailRow(
                        c,
                        Icons.person_outline,
                        '车辆关系',
                        car['ownerFlag'] == true ? '车主' : '授权车辆',
                      ),
                      _detailRow(
                        c,
                        Icons.verified_outlined,
                        '品牌',
                        field('brandName'),
                        divider: details['energyType'] != null,
                      ),
                      if (details['energyType'] != null)
                        _detailRow(
                          c,
                          Icons.bolt_outlined,
                          '能源类型',
                          field('energyType'),
                          divider: false,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _profileCard(
                  c,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.badge_outlined, size: 22, color: mutedOf(c)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '车辆识别代号（VIN）',
                              style: type(12, color: mutedOf(c)),
                            ),
                            const SizedBox(height: 6),
                            SelectableText(
                              reveal
                                  ? (vin.isEmpty ? '—' : vin)
                                  : vin.length >= 6
                                  ? '•••••• ${vin.substring(vin.length - 6)}'
                                  : '—',
                              style: type(14, weight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: reveal ? '隐藏车架号' : '显示车架号',
                        onPressed: () => setState(() => reveal = !reveal),
                        icon: Icon(
                          reveal
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 20,
                        ),
                      ),
                      IconButton(
                        tooltip: '复制车架号',
                        onPressed: reveal && vin.isNotEmpty
                            ? () {
                                Clipboard.setData(ClipboardData(text: vin));
                                toast(c, '车架号已复制', success: true);
                              }
                            : null,
                        icon: const Icon(Icons.copy_outlined, size: 19),
                      ),
                    ],
                  ),
                ),
                if (loading)
                  const Padding(
                    padding: EdgeInsets.all(18),
                    child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                if (loadError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: SoftCard(
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline, size: 20),
                          const SizedBox(width: 8),
                          Expanded(child: Text('部分资料暂未同步', style: type(13))),
                          TextButton(onPressed: load, child: const Text('重试')),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                OutlinedButton(
                  onPressed: car.isEmpty || state.busy
                      ? null
                      : () async {
                          if (!await confirm(c, '设为默认车辆？', '下次打开时优先显示这台爱车。')) {
                            return;
                          }
                          if (!c.mounted || !state.loggedIn) return;
                          try {
                            await state.client.setDefault(car);
                            await state.reload();
                            if (c.mounted && state.loggedIn) {
                              toast(c, '默认车辆已更新', success: true);
                            }
                          } catch (e) {
                            if (c.mounted) toast(c, '$e', success: false);
                          }
                        },
                  child: const Text('设为默认车辆'),
                ),
              ],
              if (section == 1) ...[
                VehicleStatusCard(state: state),
                const SizedBox(height: 10),
                ReadingGrid([
                  Reading(
                    Icons.speed_outlined,
                    '总里程',
                    state.value('additionalMaintenanceStatus', 'odometer'),
                    'km',
                  ),
                  Reading(
                    Icons.local_gas_station_outlined,
                    '平均油耗',
                    state.value('runningStatus', 'aveFuelConsumption'),
                    'L/100km',
                  ),
                  Reading(
                    Icons.water_drop_outlined,
                    '剩余油量',
                    state.value('runningStatus', 'fuelLevelPct'),
                    '%',
                  ),
                  Reading(
                    Icons.route_outlined,
                    '续航里程',
                    state.value('basic', 'distanceToEmpty'),
                    'km',
                  ),
                  Reading(
                    Icons.thermostat_outlined,
                    '车内温度',
                    state.value('climateStatus', 'interiorTemp'),
                    '°C',
                  ),
                ]),
              ],
              if (section == 2)
                ReadingGrid([
                  for (final e in tirePositions.entries)
                    Reading(
                      Icons.tire_repair_outlined,
                      '${e.value} · ${tireTemperature(state, e.key)}°C',
                      tirePressure(state, e.key),
                      'bar',
                      tireWarning(state, e.key),
                    ),
                ]),
              if (section == 3)
                ReadingGrid([
                  Reading(
                    Icons.thermostat_outlined,
                    '冷却液温度',
                    state.value('runningStatus', 'engineCoolantTemperature'),
                    '°C',
                  ),
                  Reading(
                    Icons.battery_charging_full_rounded,
                    '蓄电池电压',
                    state.value('additionalMaintenanceStatus', 'voltage'),
                    'V',
                  ),
                  Reading(
                    Icons.build_outlined,
                    '距保养里程',
                    state.value(
                      'additionalMaintenanceStatus',
                      'distanceToService',
                    ),
                    'km',
                  ),
                  Reading(
                    Icons.event_outlined,
                    '距保养天数',
                    state.value('additionalMaintenanceStatus', 'daysToService'),
                    '天',
                  ),
                ]),
              if (section > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Center(
                    child: Text(
                      '车辆上报 ${state.updateTime}',
                      style: type(12, color: mutedOf(c)),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}

class HealthPage extends StatelessWidget {
  final AppState state;
  const HealthPage({super.key, required this.state});
  @override
  Widget build(BuildContext c) => StateView(
    state: state,
    builder: (c) {
      final warn = tirePositions.keys.where((k) => tireWarning(state, k));
      final status = vehicleStatus(state);
      // Lights may be on for a reason; anything else was left open.
      final open = status
          .where((i) => i.tone == StatusTone.alert && i.label != '车灯')
          .length;
      final known =
          tirePositions.keys.every((k) => tirePressure(state, k) != '—') &&
          status.every((i) => i.tone != StatusTone.unknown);
      return AppPage(
        title: '车辆健康',
        actions: [
          IconButton(
            tooltip: '刷新车况',
            onPressed: state.busy ? null : () => state.reload(renew: true),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
        child: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (c, box) => ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              children: [
                Text(
                  warn.isNotEmpty
                      ? '${warn.length} 个轮胎需要检查'
                      : open > 0
                      ? '$open 项未关好'
                      : known
                      ? '未发现上报异常'
                      : '部分数据待同步',
                  style: type(
                    24,
                    weight: FontWeight.w600,
                    color: warn.isNotEmpty
                        ? Theme.of(c).colorScheme.error
                        : open > 0
                        ? (Theme.of(c).brightness == Brightness.dark
                              ? const Color(0xffffb35c)
                              : const Color(0xffb25e00))
                        : null,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '车辆上报 ${state.updateTime}',
                  style: type(13, color: mutedOf(c)),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height:
                      (box.maxHeight -
                              360 * (MediaQuery.textScalerOf(c).scale(14) / 14))
                          .clamp(180.0, 460.0),
                  child: HealthModel(state: state),
                ),
                const SizedBox(height: 8),
                SoftCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 4,
                  ),
                  child: Column(
                    children: [
                      for (final (rowIndex, row) in [
                        [
                          (
                            '蓄电池电压',
                            state.value(
                              'additionalMaintenanceStatus',
                              'voltage',
                            ),
                            'V',
                          ),
                          (
                            '冷却液温度',
                            state.value(
                              'runningStatus',
                              'engineCoolantTemperature',
                            ),
                            '°C',
                          ),
                        ],
                        [
                          (
                            '总里程',
                            state.value(
                              'additionalMaintenanceStatus',
                              'odometer',
                            ),
                            'km',
                          ),
                          (
                            '车内温度',
                            state.value('climateStatus', 'interiorTemp'),
                            '°C',
                          ),
                        ],
                        [
                          (
                            '距保养里程',
                            state.value(
                              'additionalMaintenanceStatus',
                              'distanceToService',
                            ),
                            'km',
                          ),
                          (
                            '距保养天数',
                            state.value(
                              'additionalMaintenanceStatus',
                              'daysToService',
                            ),
                            '天',
                          ),
                        ],
                      ].indexed) ...[
                        if (rowIndex > 0)
                          Divider(
                            height: 1,
                            thickness: .5,
                            color: Theme.of(
                              c,
                            ).colorScheme.outlineVariant.withValues(alpha: .5),
                          ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final (index, reading) in row.indexed) ...[
                                if (index > 0) const SizedBox(width: 24),
                                Expanded(
                                  child: Semantics(
                                    label:
                                        '${reading.$1} ${reading.$2}${reading.$2 == '—' ? '' : reading.$3}',
                                    excludeSemantics: true,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          reading.$1,
                                          style: type(12, color: mutedOf(c)),
                                        ),
                                        const SizedBox(height: 6),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Text.rich(
                                            TextSpan(
                                              children: [
                                                TextSpan(
                                                  text: reading.$2,
                                                  style: type(
                                                    24,
                                                    weight: FontWeight.w500,
                                                  ),
                                                ),
                                                if (reading.$2 != '—')
                                                  TextSpan(
                                                    text: '  ${reading.$3}',
                                                    style: type(
                                                      12,
                                                      color: mutedOf(c),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
