import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'xray_shapes.dart';

/// Light lines on dark, blueprint ink on light.
Color xrayTintOf(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xffa9d4ff)
    : const Color(0xff285c96);

/// See-through car from above. [glow] lights named parts of [xrayShapes].
class XrayView extends StatelessWidget {
  final Map<String, Color> glow;
  const XrayView({super.key, this.glow = const {}});
  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: .64,
    child: CustomPaint(
      foregroundPainter: _GlowPainter(glow),
      child: Image.asset(
        'assets/images/cabin/xray.webp',
        color: xrayTintOf(context),
        fit: BoxFit.fill,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
      ),
    ),
  );
}

class _GlowPainter extends CustomPainter {
  final Map<String, Color> glow;
  _GlowPainter(this.glow);
  @override
  void paint(Canvas c, Size s) {
    for (final e in glow.entries) {
      final pts = xrayShapes[e.key];
      if (pts == null) continue;
      final path = Path()
        ..addPolygon([
          for (final p in pts) Offset(p.dx * s.width, p.dy * s.height),
        ], true);
      c.drawPath(
        path,
        Paint()
          ..color = e.value.withValues(alpha: e.value.a * .34)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
      c.drawPath(
        path,
        Paint()..color = e.value.withValues(alpha: e.value.a * .2),
      );
      c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeJoin = StrokeJoin.round
          ..color = e.value,
      );
    }
  }

  @override
  bool shouldRepaint(_GlowPainter old) =>
      old.glow.length != glow.length ||
      glow.entries.any((e) => old.glow[e.key] != e.value);
}

/// Drag to turn the car around. Spins once when it appears, then rests.
class CarTurntable extends StatefulWidget {
  final double rest, zoom;
  const CarTurntable({super.key, this.rest = 4, this.zoom = 1});
  static const frames = 36;
  @override
  State<CarTurntable> createState() => _CarTurntableState();
}

class _CarTurntableState extends State<CarTurntable>
    with SingleTickerProviderStateMixin {
  late final turn = AnimationController.unbounded(
    vsync: this,
    value: widget.rest,
  );
  bool started = false;
  static AssetImage frame(int i) =>
      AssetImage('assets/images/turn/${'$i'.padLeft(2, '0')}.webp');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    started = true;
    for (var i = 0; i < CarTurntable.frames; i++) {
      precacheImage(frame(i), context);
    }
    if (!MediaQuery.disableAnimationsOf(context)) {
      turn.value = widget.rest - 14;
      turn.animateTo(
        widget.rest,
        duration: const Duration(milliseconds: 1800),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    turn.dispose();
    super.dispose();
  }

  void go(double by) => turn.animateTo(
    (turn.value + by).roundToDouble(),
    duration: const Duration(milliseconds: 500),
    curve: Curves.easeOutCubic,
  );

  @override
  Widget build(BuildContext context) => Semantics(
    label: '车辆三维透视图',
    hint: '左右滑动旋转',
    onIncrease: () => go(4),
    onDecrease: () => go(-4),
    value: '',
    increasedValue: '',
    decreasedValue: '',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (_) => turn.stop(),
      onHorizontalDragUpdate: (d) => turn.value -= d.delta.dx / 9,
      onHorizontalDragEnd: (d) =>
          go(-(d.velocity.pixelsPerSecond.dx / 90).clamp(-18.0, 18.0)),
      child: AspectRatio(
        aspectRatio: 1.8,
        child: AnimatedBuilder(
          animation: turn,
          builder: (_, child) => Transform.scale(
            scale: widget.zoom,
            child: Image(
              image: frame(turn.value.round() % CarTurntable.frames),
              color: xrayTintOf(context),
              fit: BoxFit.contain,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Concentric rings on the ground. [pulse] 0..1 sends one wave outwards.
class RadarPainter extends CustomPainter {
  final Color color;
  final double pulse;
  const RadarPainter(this.color, this.pulse);
  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.translate(s.width / 2, s.height * .62);
    c.scale(1, .36);
    final r = s.width * .56;
    c.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [color.withValues(alpha: .26), color.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: r)),
    );
    Paint ring(double a) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = color.withValues(alpha: a);
    for (final k in [.4, .64, .88]) {
      c.drawCircle(Offset.zero, r * k, ring(.28 * (1.1 - k)));
    }
    if (pulse > 0 && pulse < 1) {
      for (final d in [0.0, .18, .36]) {
        final p = math.max(0.0, pulse - d);
        c.drawCircle(
          Offset.zero,
          r * p,
          ring((1 - pulse) * .8)..strokeWidth = 3,
        );
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(RadarPainter old) =>
      old.color != color || old.pulse != pulse;
}
