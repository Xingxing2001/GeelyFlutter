import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

/// The owner's cockpit at night. Ambient strips take the air colour.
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
  static const aspect = 1216 / 800;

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
          Image.asset(
            dark
                ? 'assets/images/cabin/cockpit.webp'
                : 'assets/images/cabin/cockpit_day.webp',
            cacheWidth: 1440,
            fit: BoxFit.fill,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
          ),
          TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: air),
            duration: const Duration(milliseconds: 400),
            builder: (_, c, _) => Image.asset(
              'assets/images/cabin/cockpit_light.webp',
              fit: BoxFit.fill,
              color: c,
              filterQuality: FilterQuality.medium,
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
    // Vents of the real dashboard, blowing towards the seats.
    for (final (i, from, to) in const [
      (0, Offset(238, 215), Offset(250, 600)),
      (1, Offset(590, 285), Offset(400, 640)),
      (2, Offset(690, 285), Offset(850, 640)),
      (3, Offset(1010, 246), Offset(1010, 600)),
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
