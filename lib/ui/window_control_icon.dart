import 'package:material_ui/material_ui.dart';

/// Automotive glass outlines, drawn consistently on a 28-point canvas.
class WindowControlIcon extends StatelessWidget {
  final String target;
  final Color color;
  const WindowControlIcon({
    super.key,
    required this.target,
    required this.color,
  });
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: 28,
      height: 24,
      child: CustomPaint(painter: _GlassPainter(target, color)),
    ),
  );
}

class _GlassPainter extends CustomPainter {
  final String target;
  final Color color;
  const _GlassPainter(this.target, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 28, size.height / 24);
    final pen = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (target == 'window' || target == 'ventilate') {
      final outline = Path()
        ..moveTo(3, 20)
        ..lineTo(3, 10)
        ..lineTo(13, 3)
        ..lineTo(25, 3)
        ..lineTo(25, 20)
        ..close();
      canvas.drawPath(outline, pen);
      if (target == 'ventilate') {
        canvas.drawLine(const Offset(6, 11), const Offset(22, 7), pen);
        canvas.drawLine(const Offset(14, 12), const Offset(14, 17), pen);
        canvas.drawPath(
          Path()
            ..moveTo(11.5, 15)
            ..lineTo(14, 17.5)
            ..lineTo(16.5, 15),
          pen,
        );
      } else {
        canvas.drawLine(const Offset(16, 7), const Offset(12, 12), pen);
        canvas.drawLine(const Offset(20, 8), const Offset(16, 13), pen);
      }
      return;
    }
    // Roof viewed from above, with inset glazing or a retracting roller blind.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(5, 1, 18, 22),
        const Radius.circular(4),
      ),
      pen,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(8, 5, 12, 14),
        const Radius.circular(1.5),
      ),
      pen,
    );
    if (target == 'sunshade') {
      for (final y in [8.0, 11.0, 14.0]) {
        canvas.drawLine(Offset(8, y), Offset(20, y), pen);
      }
      canvas.drawLine(const Offset(12, 17), const Offset(16, 17), pen);
    } else {
      canvas.drawLine(const Offset(10, 10), const Offset(15, 6), pen);
      canvas.drawLine(const Offset(13, 13), const Offset(18, 9), pen);
    }
  }

  @override
  bool shouldRepaint(_GlassPainter old) =>
      old.target != target || old.color != color;
}
