import 'package:material_ui/material_ui.dart';
import '../models/app_state.dart';
import 'components.dart';
import 'design.dart';

const tirePositions = {
  'Driver': '左前轮',
  'Passenger': '右前轮',
  'DriverRear': '左后轮',
  'PassengerRear': '右后轮',
};
String tirePressure(AppState state, String wheel) {
  final n = double.tryParse(
    '${state.status['additionalMaintenanceStatus']?['tyreStatus$wheel']}',
  );
  return n == null || !n.isFinite || n <= 0 || n > 600
      ? '—'
      : (n / 100).toStringAsFixed(2);
}

String tireTemperature(AppState state, String wheel) {
  final n = double.tryParse(
    '${state.status['additionalMaintenanceStatus']?['tyreTemp$wheel']}',
  );
  return n == null || !n.isFinite || n < -40 || n > 150
      ? '—'
      : n.toStringAsFixed(0);
}

bool tireWarning(AppState state, String wheel) => [
  'tyrePreWarning$wheel',
  'tyreTempWarning$wheel',
].any((k) => '${state.status['additionalMaintenanceStatus']?[k]}' == '1');

class TyreGrid extends StatelessWidget {
  final AppState state;
  const TyreGrid({super.key, required this.state});
  @override
  Widget build(BuildContext c) => Column(
    children: [
      for (final row in const [
        ['Driver', 'Passenger'],
        ['DriverRear', 'PassengerRear'],
      ])
        Padding(
          padding: EdgeInsets.only(top: row.first == 'Driver' ? 0 : 10),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _tyre(c, row[0])),
                const SizedBox(width: 10),
                Expanded(child: _tyre(c, row[1])),
              ],
            ),
          ),
        ),
    ],
  );

  Widget _tyre(BuildContext c, String wheel) {
    final e = MapEntry(wheel, tirePositions[wheel]!);
    final warn = tireWarning(state, wheel);
    final colors = Theme.of(c).colorScheme;
    void open() {
      final vin = state.vin, scope = state.garage.accountKey;
      showModalBottomSheet(
        context: c,
        showDragHandle: true,
        builder: (sheet) => StateView(
          state: state,
          builder: (sheet) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child:
                  state.vin != vin ||
                      state.garage.accountKey != scope ||
                      !state.loggedIn
                  ? const EmptyView('车辆已变更', '请返回查看当前车辆')
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(e.value, style: type(21, weight: FontWeight.w600)),
                        InfoRow('胎压', '${tirePressure(state, e.key)} bar'),
                        InfoRow('轮胎温度', '${tireTemperature(state, e.key)} °C'),
                        InfoRow(
                          '车辆告警',
                          tireWarning(state, e.key)
                              ? '请检查轮胎'
                              : [
                                      'tyrePreWarning${e.key}',
                                      'tyreTempWarning${e.key}',
                                    ].every(
                                      (k) =>
                                          '${state.status['additionalMaintenanceStatus']?[k]}' ==
                                          '0',
                                    ) &&
                                    tirePressure(state, e.key) != '—'
                              ? '未上报告警'
                              : '暂无有效上报',
                        ),
                      ],
                    ),
            ),
          ),
        ),
      );
    }

    return Semantics(
      button: true,
      label:
          '${e.value}胎压${tirePressure(state, wheel)}bar，温度${tireTemperature(state, wheel)}度',
      child: PressScale(
        child: SoftCard(
          padding: EdgeInsets.zero,
          child: InkWell(
            onTap: open,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          e.value,
                          style: type(13, color: colors.onSurfaceVariant),
                        ),
                      ),
                      Text(
                        '${tireTemperature(state, wheel)}°C',
                        style: type(13, color: colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          tirePressure(state, wheel),
                          style: type(
                            28,
                            weight: FontWeight.w500,
                            color: warn ? colors.error : null,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'bar',
                          style: type(13, color: colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
