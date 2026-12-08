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

class HealthDiagram extends StatelessWidget {
  final AppState state;
  const HealthDiagram({super.key, required this.state});
  @override
  Widget build(BuildContext c) => LayoutBuilder(
    builder: (c, box) => SizedBox(
      height: 360,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _ChassisPainter(Theme.of(c).colorScheme),
            ),
          ),
          for (final e in tirePositions.entries)
            Positioned(
              top: e.key.endsWith('Rear') ? 220 : 35,
              left: e.key.startsWith('Driver') ? 0 : null,
              right: e.key.startsWith('Passenger') ? 0 : null,
              width: (box.maxWidth * .28).clamp(82, 108).toDouble(),
              child: Semantics(
                button: true,
                label:
                    '${e.value}胎压${tirePressure(state, e.key)}bar，温度${tireTemperature(state, e.key)}度',
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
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
                                      Text(
                                        e.value,
                                        style: type(
                                          21,
                                          weight: FontWeight.w600,
                                        ),
                                      ),
                                      InfoRow(
                                        '胎压',
                                        '${tirePressure(state, e.key)} bar',
                                      ),
                                      InfoRow(
                                        '轮胎温度',
                                        '${tireTemperature(state, e.key)} °C',
                                      ),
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
                                                  tirePressure(state, e.key) !=
                                                      '—'
                                            ? '未上报告警'
                                            : '暂无有效上报',
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(c).colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        Text(e.value, style: type(11, color: mutedOf(c))),
                        const SizedBox(height: 6),
                        Text(
                          tirePressure(state, e.key),
                          style: type(
                            22,
                            weight: FontWeight.w600,
                            color: tireWarning(state, e.key)
                                ? Theme.of(c).colorScheme.error
                                : null,
                          ),
                        ),
                        Text(
                          'bar · ${tireTemperature(state, e.key)}°C',
                          style: type(10, color: mutedOf(c)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _ChassisPainter extends CustomPainter {
  final ColorScheme colors;
  _ChassisPainter(this.colors);
  @override
  void paint(Canvas c, Size s) {
    final x = s.width / 2, w = s.width * .34;
    final body = Rect.fromLTWH(x - w / 2, 12, w, s.height - 24);
    final p = Paint()..color = colors.primary.withValues(alpha: .11);
    c.drawRRect(RRect.fromRectAndRadius(body, const Radius.circular(46)), p);
    p
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = colors.onSurfaceVariant.withValues(alpha: .65);
    c.drawRRect(RRect.fromRectAndRadius(body, const Radius.circular(46)), p);
    final glass = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          colors.primary.withValues(alpha: .24),
          colors.primary.withValues(alpha: .04),
        ],
      ).createShader(body);
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x - w * .35, 85, w * .7, 166),
        const Radius.circular(22),
      ),
      glass,
    );
    final frame = Paint()
      ..color = colors.primary.withValues(alpha: .4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final y in [100.0, 230.0]) {
      c.drawLine(Offset(x - w / 2, y), Offset(x + w / 2, y), frame);
    }
    final wheel = Paint()..color = colors.onSurface.withValues(alpha: .8);
    for (final y in [65.0, 260.0]) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - w / 2 - 5, y, 11, 42),
          const Radius.circular(4),
        ),
        wheel,
      );
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x + w / 2 - 6, y, 11, 42),
          const Radius.circular(4),
        ),
        wheel,
      );
    }
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x - 25, 42, 50, 28),
        const Radius.circular(8),
      ),
      Paint()..color = colors.primary.withValues(alpha: .28),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x - 18, 268, 36, 38),
        const Radius.circular(6),
      ),
      Paint()..color = colors.primary.withValues(alpha: .28),
    );
    for (final y in [38.0, 324.0]) {
      c.drawLine(
        Offset(x - w * .22, y),
        Offset(x + w * .22, y),
        Paint()
          ..color = colors.primary
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_ChassisPainter old) => old.colors != colors;
}
