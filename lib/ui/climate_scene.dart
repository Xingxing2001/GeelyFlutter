import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

/// Modeled dual-display cockpit with temperature preview airflow.
/// Decorative: it follows the chosen temperature, not a vehicle report.
class CockpitScene extends StatelessWidget {
  final Color air;
  final Animation<double> flow;
  final double Function() strength;
  const CockpitScene({
    super.key,
    required this.air,
    required this.flow,
    required this.strength,
  });
  static const aspect = 3 / 2;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AspectRatio(
      aspectRatio: aspect,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Dusk through the windscreen.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -.22),
                radius: .34,
                colors: [air.withValues(alpha: .34), air.withValues(alpha: 0)],
              ),
            ),
          ),
          ShaderMask(
            shaderCallback: (rect) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                Colors.white,
                Colors.white,
                Colors.transparent,
              ],
              stops: [0, .14, .78, 1],
            ).createShader(rect),
            blendMode: BlendMode.dstIn,
            child: Image.asset(
              'assets/images/cabin/cockpit-model.png',
              cacheWidth: 1440,
              fit: BoxFit.fill,
              excludeFromSemantics: true,
            ),
          ),
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: flow,
              builder: (_, _) => CustomPaint(
                painter: _AirPainter(air, flow.value, strength(), dark: dark),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AirPainter extends CustomPainter {
  final Color air;
  final double phase, strength;
  final bool dark;
  _AirPainter(this.air, this.phase, this.strength, {required this.dark});
  @override
  void paint(Canvas c, Size s) {
    if (strength <= .01) return;
    c.scale(s.width / 1216, s.height / 800);
    final bright = dark ? Color.lerp(air, Colors.white, .35)! : air;
    // Model vent anchors, in the normalized 1216 × 800 canvas.
    for (final (i, from, to) in const [
      (0, Offset(180, 335), Offset(250, 600)),
      (1, Offset(550, 398), Offset(400, 640)),
      (2, Offset(690, 398), Offset(850, 640)),
      (3, Offset(1040, 335), Offset(1010, 600)),
    ]) {
      final sway = math.sin(phase * 2 * math.pi + i * 1.7) * 26;
      final mid = Offset.lerp(from, to, .5)! + Offset(sway, -30);
      final path = Path()
        ..moveTo(from.dx, from.dy)
        ..quadraticBezierTo(mid.dx, mid.dy, to.dx - sway, to.dy);
      for (final (width, alpha, blur) in const [
        (64.0, .20, 26.0),
        (22.0, .16, 9.0),
      ]) {
        c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = width
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur)
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                bright.withValues(alpha: alpha * strength * 1.6),
                air.withValues(alpha: alpha * strength),
                air.withValues(alpha: 0),
              ],
            ).createShader(Rect.fromPoints(from, to)),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_AirPainter o) =>
      o.air != air ||
      o.phase != phase ||
      o.strength != strength ||
      o.dark != dark;
}
