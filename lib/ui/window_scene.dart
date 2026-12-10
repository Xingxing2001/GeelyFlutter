import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'cabin_assets.dart';
import 'design.dart';

const windowSeats = [
  ('winPosDriver', '主驾', true, .31),
  ('winPosPassenger', '副驾', false, .31),
  ('winPosDriverRear', '左后', true, .55),
  ('winPosPassengerRear', '右后', false, .55),
];

String windowPositionText(double? value) => value == null
    ? '未知'
    : value == 0
    ? '已关闭'
    : value == 100
    ? '已开启'
    : '半开';

class WindowScene extends StatelessWidget {
  final Map<String, double?> positions;
  const WindowScene({super.key, required this.positions});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = math.min(box.maxWidth * .69, box.maxHeight * .6);
      final car = Rect.fromLTWH(
        (box.maxWidth - width) / 2,
        (box.maxHeight - width / .6) / 2,
        width,
        width / .6,
      );
      final amber = Theme.of(context).brightness == Brightness.dark
          ? const Color(0xffffb35c)
          : const Color(0xffa65400);
      return Stack(
        children: [
          Positioned.fromRect(
            rect: car,
            child: Image(
              image: windowsModel,
              fit: BoxFit.fill,
              excludeFromSemantics: true,
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _WindowLines(car, positions, amber, mutedOf(context)),
              ),
            ),
          ),
          for (final w in windowSeats)
            Positioned(
              left: w.$3 ? 0 : null,
              right: w.$3 ? null : 0,
              top: car.top + car.height * w.$4 - 18,
              child: Semantics(
                label: '${w.$2}${windowPositionText(positions[w.$1])}',
                excludeSemantics: true,
                child: SizedBox(
                  width: 86,
                  child: Column(
                    crossAxisAlignment: w.$3
                        ? CrossAxisAlignment.start
                        : CrossAxisAlignment.end,
                    children: [
                      Text(w.$2, style: type(12, color: mutedOf(context))),
                      const SizedBox(height: 3),
                      Text(
                        windowPositionText(positions[w.$1]),
                        style: type(
                          13,
                          weight: FontWeight.w500,
                          color: (positions[w.$1] ?? 0) > 0
                              ? amber
                              : Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _WindowLines extends CustomPainter {
  final Rect car;
  final Map<String, double?> positions;
  final Color amber, muted;
  _WindowLines(this.car, this.positions, this.amber, this.muted);
  @override
  void paint(Canvas canvas, Size size) {
    for (final w in windowSeats) {
      final open = (positions[w.$1] ?? 0) > 0;
      final color = open ? amber : muted;
      final point = Offset(
        car.left + car.width * (w.$3 ? .17 : .83),
        car.top + car.height * w.$4,
      );
      final edge = Offset(w.$3 ? 0 : size.width, point.dy + 25);
      canvas.drawPath(
        Path()
          ..moveTo(point.dx, point.dy)
          ..lineTo(edge.dx + (w.$3 ? 60 : -60), edge.dy)
          ..lineTo(edge.dx, edge.dy),
        Paint()
          ..color = color.withValues(alpha: .65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = .8,
      );
      canvas.drawCircle(point, 2.5, Paint()..color = color);
      if (open) {
        canvas.drawOval(
          Rect.fromCenter(
            center: point,
            width: car.width * .09,
            height: car.height * .10,
          ),
          Paint()
            ..color = color.withValues(alpha: .22)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_WindowLines old) =>
      old.car != car ||
      old.positions != positions ||
      old.amber != amber ||
      old.muted != muted;
}
