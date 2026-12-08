import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../api/features.dart';
import '../models/app_state.dart';
import 'car_view.dart';
import 'components.dart';
import 'design.dart';
import 'health_diagram.dart';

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
                      Image.asset('assets/images/car.png', height: 145),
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

  String reading(String group, String key, String suffix) {
    final value = widget.state.value(group, key);
    return value == '—' ? '—' : '$value $suffix';
  }

  String field(String key) {
    final v = details[key] ?? widget.state.selected?[key];
    return v == null || '$v'.trim().isEmpty ? '—' : '$v';
  }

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
        final state = widget.state,
            car = state.selected ?? {},
            color = Theme.of(c).colorScheme;
        final vin = '${car['vin'] ?? ''}';
        return RefreshIndicator(
          onRefresh: refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
            children: [
              SizedBox(height: 190, child: CarView(CarLook.of(state))),
              Center(
                child: Text(
                  field('seriesName') == '—'
                      ? field('modelName')
                      : field('seriesName'),
                  style: type(23, weight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(state.plate, style: type(14, color: mutedOf(c))),
              ),
              const SizedBox(height: 24),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < 4; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: ChoiceChip(
                          label: Text(['车辆资料', '车辆状态', '轮胎', '动力与电池'][i]),
                          selected: section == i,
                          onSelected: (_) => setState(() => section = i),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (section == 0) ...[
                SoftCard(
                  child: Column(
                    children: [
                      InfoRow(
                        '车型',
                        field('modelName') == '—'
                            ? field('seriesName')
                            : field('modelName'),
                      ),
                      InfoRow('车身颜色', field('colorName')),
                      InfoRow('车辆关系', car['ownerFlag'] == true ? '车主' : '授权车辆'),
                      InfoRow('品牌', field('brandName')),
                      if (details['energyType'] != null)
                        InfoRow('能源类型', field('energyType')),
                      Divider(color: color.outlineVariant),
                      Row(
                        children: [
                          Text('车架号', style: type(13, color: mutedOf(c))),
                          const Spacer(),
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
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: SelectableText(
                              reveal
                                  ? (vin.isEmpty ? '—' : vin)
                                  : vin.length >= 6
                                  ? '•••••• ${vin.substring(vin.length - 6)}'
                                  : '—',
                              style: type(15, weight: FontWeight.w500),
                            ),
                          ),
                          if (reveal && vin.isNotEmpty)
                            IconButton(
                              tooltip: '复制车架号',
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: vin));
                                toast(c, '车架号已复制', success: true);
                              },
                              icon: const Icon(Icons.copy_outlined, size: 20),
                            ),
                        ],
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
              if (section == 1)
                SoftCard(
                  child: Column(
                    children: [
                      InfoRow(
                        '总里程',
                        reading(
                          'additionalMaintenanceStatus',
                          'odometer',
                          'km',
                        ),
                        icon: Icons.speed_outlined,
                      ),
                      InfoRow(
                        '平均油耗',
                        reading(
                          'runningStatus',
                          'aveFuelConsumption',
                          'L/100km',
                        ),
                        icon: Icons.local_gas_station_outlined,
                      ),
                      InfoRow(
                        '剩余油量',
                        reading('runningStatus', 'fuelLevelPct', '%'),
                      ),
                      InfoRow(
                        '续航里程',
                        reading('basic', 'distanceToEmpty', 'km'),
                      ),
                      InfoRow(
                        '车内温度',
                        reading('climateStatus', 'interiorTemp', '°C'),
                      ),
                      InfoRow(
                        '车锁',
                        state.locked == null
                            ? '—'
                            : state.locked!
                            ? '已锁定'
                            : '已解锁',
                        icon: Icons.lock_outline,
                      ),
                      InfoRow('车辆上报', state.updateTime),
                    ],
                  ),
                ),
              if (section == 2)
                SoftCard(
                  child: Column(
                    children: [
                      for (final e in tirePositions.entries) ...[
                        InfoRow(
                          '${e.value}胎压',
                          '${tirePressure(state, e.key)} bar',
                          icon: Icons.tire_repair_outlined,
                        ),
                        InfoRow('轮胎温度', '${tireTemperature(state, e.key)} °C'),
                      ],
                    ],
                  ),
                ),
              if (section == 3)
                SoftCard(
                  child: Column(
                    children: [
                      InfoRow(
                        '冷却液温度',
                        reading(
                          'runningStatus',
                          'engineCoolantTemperature',
                          '°C',
                        ),
                        icon: Icons.thermostat_outlined,
                      ),
                      InfoRow(
                        '蓄电池电压',
                        reading('additionalMaintenanceStatus', 'voltage', 'V'),
                        icon: Icons.battery_std_outlined,
                      ),
                      InfoRow(
                        '距保养里程',
                        reading(
                          'additionalMaintenanceStatus',
                          'distanceToService',
                          'km',
                        ),
                      ),
                      InfoRow(
                        '距保养天数',
                        reading(
                          'additionalMaintenanceStatus',
                          'daysToService',
                          '天',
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

class HealthPage extends StatelessWidget {
  final AppState state;
  const HealthPage({super.key, required this.state});
  @override
  Widget build(BuildContext c) => AppPage(
    title: '车辆健康',
    actions: [
      IconButton(
        tooltip: '刷新车况',
        onPressed: state.busy ? null : () => state.reload(renew: true),
        icon: const Icon(Icons.refresh_rounded),
      ),
    ],
    child: StateView(
      state: state,
      builder: (c) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 30),
        children: [
          Row(
            children: [
              Text('轮胎与底盘', style: type(23, weight: FontWeight.w500)),
              const Spacer(),
              Text(state.updateTime, style: type(10, color: mutedOf(c))),
            ],
          ),
          const SizedBox(height: 12),
          HealthDiagram(state: state),
          const SizedBox(height: 16),
          SoftCard(
            child: Column(
              children: [
                InfoRow(
                  '车门锁',
                  state.locked == null
                      ? '—'
                      : state.locked!
                      ? '已锁定'
                      : '未锁定',
                  icon: Icons.lock_outline,
                ),
                InfoRow(
                  '车内温度',
                  '${state.value('climateStatus', 'interiorTemp')} °C',
                  icon: Icons.thermostat_outlined,
                ),
                InfoRow(
                  '总里程',
                  '${state.value('additionalMaintenanceStatus', 'odometer')} km',
                  icon: Icons.speed_outlined,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SoftCard(
            child: Column(
              children: [
                InfoRow(
                  '冷却液温度',
                  '${state.value('runningStatus', 'engineCoolantTemperature')} °C',
                  icon: Icons.water_drop_outlined,
                ),
                InfoRow(
                  '蓄电池电压',
                  '${state.value('additionalMaintenanceStatus', 'voltage')} V',
                  icon: Icons.battery_std_outlined,
                ),
                InfoRow(
                  '距保养里程',
                  '${state.value('additionalMaintenanceStatus', 'distanceToService')} km',
                  icon: Icons.build_outlined,
                ),
                InfoRow(
                  '距保养天数',
                  '${state.value('additionalMaintenanceStatus', 'daysToService')} 天',
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
