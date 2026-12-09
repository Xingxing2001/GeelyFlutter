import 'package:material_ui/material_ui.dart';
import '../models/app_state.dart';
import 'design.dart';

enum StatusTone { good, alert, unknown }

class StatusItem {
  final IconData icon;
  final String label, value;
  final StatusTone tone;
  const StatusItem(this.icon, this.label, this.value, this.tone);
}

/// Everything the car reports about itself. Missing reports stay unknown.
List<StatusItem> vehicleStatus(AppState state) {
  dynamic read(String g, String k) {
    final m = state.status[g];
    return m is Map ? m[k] : null;
  }

  bool? flag(String g, String k) => switch ('${read(g, k)}'.toLowerCase()) {
    '1' || 'true' => true,
    '0' || 'false' => false,
    _ => null,
  };
  StatusItem item(
    IconData icon,
    String label,
    bool? bad,
    String good,
    String alert,
  ) => StatusItem(
    icon,
    label,
    bad == null
        ? '暂无数据'
        : bad
        ? alert
        : good,
    bad == null
        ? StatusTone.unknown
        : bad
        ? StatusTone.alert
        : StatusTone.good,
  );
  // One positive report is enough to warn; all clear needs every one.
  StatusItem group(IconData icon, String label, Map<String, bool?> parts) {
    final open = [
      for (final e in parts.entries)
        if (e.value == true) e.key,
    ];
    return open.isNotEmpty
        ? StatusItem(icon, label, '${open.join('、')}未关', StatusTone.alert)
        : item(
            icon,
            label,
            parts.values.every((v) => v == false) ? false : null,
            '已关闭',
            '',
          );
  }

  bool? window(String k) {
    final v = double.tryParse('${read('climateStatus', k)}');
    return v == null || !v.isFinite || v < 0 || v > 100 ? null : v > 0;
  }

  final speed = double.tryParse('${read('basic', 'speed')}');
  final engine = '${read('basic', 'engineStatus')}'.toLowerCase();
  final lights = [
    flag('runningStatus', 'loBeam'),
    flag('runningStatus', 'hiBeam'),
  ];
  const seats = {
    '主驾': 'Driver',
    '副驾': 'Passenger',
    '左后': 'DriverRear',
    '右后': 'PassengerRear',
  };
  return [
    item(
      Icons.lock_outline_rounded,
      '车锁',
      state.locked == null ? null : !state.locked!,
      '已锁定',
      '未锁定',
    ),
    group(Icons.sensor_door_outlined, '车门', {
      for (final e in seats.entries)
        e.key: flag('drivingSafetyStatus', 'doorOpenStatus${e.value}'),
    }),
    group(Icons.window_outlined, '车窗', {
      for (final e in seats.entries) e.key: window('winPos${e.value}'),
    }),
    item(
      Icons.car_repair_outlined,
      '引擎盖',
      flag('drivingSafetyStatus', 'engineHoodOpenStatus'),
      '已关闭',
      '未关闭',
    ),
    item(
      Icons.luggage_outlined,
      '后备厢',
      flag('drivingSafetyStatus', 'trunkOpenStatus'),
      '已关闭',
      '未关闭',
    ),
    item(
      Icons.highlight_outlined,
      '车灯',
      lights.contains(true)
          ? true
          : lights.every((l) => l == false)
          ? false
          : null,
      '已关闭',
      '已开启',
    ),
    StatusItem(
      Icons.speed_outlined,
      '行驶状态',
      speed == null || !speed.isFinite
          ? '暂无数据'
          : speed > 0
          ? '行驶中 ${speed.round()} km/h'
          : engine.contains('run')
          ? '停车，发动机运转'
          : '已停车',
      speed == null || !speed.isFinite ? StatusTone.unknown : StatusTone.good,
    ),
  ];
}

class VehicleStatusCard extends StatelessWidget {
  final AppState state;
  const VehicleStatusCard({super.key, required this.state});
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    Color tint(StatusTone t) => switch (t) {
      StatusTone.good =>
        dark ? const Color(0xff4fd6a4) : const Color(0xff0c8f66),
      StatusTone.alert =>
        dark ? const Color(0xffffb35c) : const Color(0xffb25e00),
      StatusTone.unknown => mutedOf(context),
    };
    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      child: Column(
        children: [
          for (final s in vehicleStatus(state))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Row(
                children: [
                  Icon(s.icon, size: 19, color: mutedOf(context)),
                  const SizedBox(width: 12),
                  Text(s.label, style: type(14)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      s.value,
                      textAlign: TextAlign.right,
                      style: type(
                        14,
                        weight: FontWeight.w500,
                        color: tint(s.tone),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: tint(s.tone),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
