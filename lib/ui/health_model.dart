import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../models/app_state.dart';
import 'cabin_assets.dart';
import 'design.dart';
import 'health_diagram.dart';
import 'vehicle_model_image.dart';
import 'car_view.dart';

/// Component positions are illustrative; readings come from the vehicle report.
class HealthModel extends StatelessWidget {
  final AppState state;
  const HealthModel({super.key, required this.state});
  @override
  Widget build(BuildContext c) => LayoutBuilder(
    builder: (c, box) {
      final width = math.min(box.maxWidth * .56, box.maxHeight * .6);
      final car = Rect.fromLTWH(
        (box.maxWidth - width) / 2,
        (box.maxHeight - width / .6) / 2,
        width,
        width / .6,
      );
      final readings = [
        (
          '左前轮',
          tirePressure(state, 'Driver'),
          'bar · ${tireTemperature(state, 'Driver')} °C',
          true,
          .29,
          const Offset(.12, .27),
          'Driver',
        ),
        (
          '右前轮',
          tirePressure(state, 'Passenger'),
          'bar · ${tireTemperature(state, 'Passenger')} °C',
          false,
          .29,
          const Offset(.88, .27),
          'Passenger',
        ),
        (
          '左后轮',
          tirePressure(state, 'DriverRear'),
          'bar · ${tireTemperature(state, 'DriverRear')} °C',
          true,
          .79,
          const Offset(.12, .79),
          'DriverRear',
        ),
        (
          '右后轮',
          tirePressure(state, 'PassengerRear'),
          'bar · ${tireTemperature(state, 'PassengerRear')} °C',
          false,
          .79,
          const Offset(.88, .79),
          'PassengerRear',
        ),
      ];
      return Stack(
        children: [
          Positioned.fromRect(
            rect: car,
            child: VehicleModelImage(
              image: chassisModel,
              paint: CarLook.of(state).paint,
              chassis: true,
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _HealthLines(car, [
                  for (final r in readings) (r.$4, r.$5, r.$6),
                ], mutedOf(c)),
              ),
            ),
          ),
          for (final r in readings)
            Positioned(
              left: r.$4 ? 0 : null,
              right: r.$4 ? null : 0,
              top: car.top + car.height * r.$5 - 22,
              child: Semantics(
                button: true,
                label: '${r.$1} ${r.$2} ${r.$3}',
                child: InkWell(
                  onTap: () => showTyreDetails(c, state, r.$7),
                  child: SizedBox(
                    width: 94,
                    child: Column(
                      crossAxisAlignment: r.$4
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.end,
                      children: [
                        Text(r.$1, style: type(12, color: mutedOf(c))),
                        const SizedBox(height: 3),
                        Text(
                          r.$2,
                          style: type(
                            18,
                            weight: FontWeight.w500,
                            color: tireWarning(state, r.$7)
                                ? Theme.of(c).colorScheme.error
                                : null,
                          ),
                        ),
                        Text(r.$3, style: type(11, color: mutedOf(c))),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _HealthLines extends CustomPainter {
  final Rect car;
  final List<(bool, double, Offset)> anchors;
  final Color color;
  _HealthLines(this.car, this.anchors, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color.withValues(alpha: .6)
      ..strokeWidth = .8
      ..style = PaintingStyle.stroke;
    for (final a in anchors) {
      final from = Offset(
        car.left + car.width * a.$3.dx,
        car.top + car.height * a.$3.dy,
      );
      final edge = Offset(
        a.$1 ? 0 : size.width,
        car.top + car.height * a.$2 + 42,
      );
      canvas.drawPath(
        Path()
          ..moveTo(from.dx, from.dy)
          ..lineTo(edge.dx + (a.$1 ? 78 : -78), edge.dy)
          ..lineTo(edge.dx, edge.dy),
        pen,
      );
      canvas.drawCircle(from, 2.5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_HealthLines old) => old.car != car || old.color != color;
}
