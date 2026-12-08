import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/app_state.dart';
import '../models/control_command.dart';
import 'components.dart';
import 'control_pages.dart';
import 'design.dart';
import 'seat_page.dart';

const climateMin = 15.5, climateMax = 28.5;

/// 0 is coldest, 1 is warmest.
double warmth(double temp) =>
    ((temp - climateMin) / (climateMax - climateMin)).clamp(0, 1);
Color warmthColor(double w) => w < .5
    ? Color.lerp(const Color(0xff1f8bff), const Color(0xff2fc6c0), w * 2)!
    : Color.lerp(const Color(0xff2fc6c0), const Color(0xffff7336), w * 2 - 1)!;

class ClimatePage extends StatefulWidget {
  final AppState state;
  const ClimatePage({super.key, required this.state});
  @override
  State<ClimatePage> createState() => _ClimateState();
}

class _ClimateState extends State<ClimatePage> {
  double temp = 24;
  int duration = 15;

  void set(double v) {
    final next = ((v * 2).round() / 2).clamp(climateMin, climateMax).toDouble();
    if (next == temp) return;
    HapticFeedback.selectionClick();
    setState(() => temp = next);
  }

  @override
  Widget build(BuildContext context) =>
      StateView(state: widget.state, builder: (context) => _page(context));
  Widget _page(BuildContext context) {
    final color = warmthColor(warmth(temp));
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = Theme.of(context).scaffoldBackgroundColor;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text('空调', style: type(21, weight: FontWeight.w600)),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: widget.state.remoteBlocked
                      ? null
                      : () => runControl(
                          context,
                          widget.state,
                          ControlCommand.climate(false, temp, duration),
                        ),
                  icon: const Icon(Icons.power_settings_new_rounded, size: 20),
                  label: const Text('关闭'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: widget.state.remoteBlocked
                      ? null
                      : () => runControl(
                          context,
                          widget.state,
                          ControlCommand.climate(true, temp, duration),
                        ),
                  child: Text('开启 ${temp.toStringAsFixed(1)}°'),
                ),
              ),
            ],
          ),
        ),
      ),
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -.42),
            radius: 1.05,
            colors: [
              Color.alphaBlend(color.withValues(alpha: dark ? .30 : .22), bg),
              bg,
            ],
          ),
        ),
        child: StateView(
          state: widget.state,
          builder: (context) => ListView(
            padding: EdgeInsets.fromLTRB(
              20,
              MediaQuery.paddingOf(context).top + 8,
              20,
              20,
            ),
            children: [
              Center(
                child: Text(
                  '车内 ${widget.state.value('climateStatus', 'interiorTemp')}°',
                  style: type(14, color: colors.onSurfaceVariant),
                ),
              ),
              const SizedBox(height: 8),
              // The buttons sit in the gap of the dial and must stay on top.
              SizedBox(
                height: 326,
                child: Stack(
                  alignment: Alignment.topCenter,
                  children: [
                    TempDial(value: temp, onChanged: set),
                    Positioned(
                      bottom: 0,
                      child: Row(
                        children: [
                          _step(
                            '降低温度',
                            Icons.remove_rounded,
                            () => set(temp - .5),
                          ),
                          const SizedBox(width: 56),
                          _step(
                            '升高温度',
                            Icons.add_rounded,
                            () => set(temp + .5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  _preset('强冷', 'climate', climateMin),
                  const SizedBox(width: 10),
                  _preset('舒适', 'seat', 24),
                  const SizedBox(width: 10),
                  _preset('强热', 'heat', climateMax),
                ],
              ),
              const SizedBox(height: 14),
              SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('运行时长', style: type(14, color: mutedOf(context))),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          for (final n in [10, 15, 20])
                            Expanded(child: _segment(n)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SoftCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      leading: const IconBadge(
                        Icons.airline_seat_recline_extra_rounded,
                      ),
                      title: const Text('座椅'),
                      subtitle: const Text('加热 · 通风'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () =>
                          pushPage(context, SeatPage(state: widget.state)),
                    ),
                    const Divider(height: 1, indent: 70),
                    ListTile(
                      leading: const IconBadge(Icons.air_rounded),
                      title: const Text('座舱通风'),
                      subtitle: const Text('快速换气'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: widget.state.remoteBlocked
                          ? null
                          : () => runControl(
                              context,
                              widget.state,
                              ControlCommand.ventilation(true),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _step(String label, IconData icon, VoidCallback f) =>
      IconButton.filled(
        tooltip: label,
        style: IconButton.styleFrom(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
          foregroundColor: Theme.of(context).colorScheme.onSurface,
          fixedSize: const Size(56, 56),
        ),
        onPressed: f,
        icon: Icon(icon, size: 26),
      );

  Widget _preset(String label, String icon, double value) {
    final on = temp == value;
    final color = warmthColor(warmth(value));
    return Expanded(
      child: Semantics(
        button: true,
        selected: on,
        label: '$label ${value.toStringAsFixed(1)} 度',
        excludeSemantics: true,
        onTap: () => set(value),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => set(value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: Color.alphaBlend(
                color.withValues(alpha: on ? .18 : 0),
                Theme.of(context).colorScheme.surfaceContainerLow,
              ),
              border: Border.all(
                width: 1.5,
                color: on ? color : Colors.transparent,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                LineIcon(icon, size: 26, color: on ? color : mutedOf(context)),
                const SizedBox(height: 8),
                Text(label, style: type(14, weight: FontWeight.w500)),
                const SizedBox(height: 3),
                Text(
                  '${value.toStringAsFixed(1)}°',
                  style: type(12, color: mutedOf(context)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _segment(int n) {
    final on = duration == n;
    return Semantics(
      button: true,
      selected: on,
      label: '$n 分钟',
      excludeSemantics: true,
      onTap: () => setState(() => duration = n),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => duration = n),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: on ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Text(
            '$n 分钟',
            style: type(
              14,
              color: on ? Colors.white : null,
              weight: on ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

/// Circular thermostat. Drag anywhere on the ring.
class TempDial extends StatelessWidget {
  final double value;
  final ValueChanged<double> onChanged;
  const TempDial({super.key, required this.value, required this.onChanged});
  static const size = 300.0;
  static const start = math.pi * .75, sweep = math.pi * 1.5;

  /// Null in the gap at the bottom or near the centre.
  static double? valueAt(Offset p) {
    final d = p - const Offset(size / 2, size / 2);
    if (d.distance < 64) return null;
    var a = (d.direction - start) % (2 * math.pi);
    if (a < 0) a += 2 * math.pi;
    if (a > sweep) return null;
    return climateMin + (climateMax - climateMin) * a / sweep;
  }

  @override
  Widget build(BuildContext context) {
    void drag(Offset p) {
      final v = valueAt(p);
      // Ignore jumps across the gap between coldest and warmest.
      if (v != null && (v - value).abs() < 6) onChanged(v);
    }

    void tap(Offset p) {
      final v = valueAt(p);
      if (v != null && (p - const Offset(150, 150)).distance > 96) onChanged(v);
    }

    final text = '${value.toStringAsFixed(1)} 度';
    return Semantics(
      slider: true,
      label: '目标温度',
      value: text,
      increasedValue:
          '${math.min(climateMax, value + .5).toStringAsFixed(1)} 度',
      decreasedValue:
          '${math.max(climateMin, value - .5).toStringAsFixed(1)} 度',
      onIncrease: () => onChanged(value + .5),
      onDecrease: () => onChanged(value - .5),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) => tap(d.localPosition),
        onHorizontalDragUpdate: (d) => drag(d.localPosition),
        // Both axes, so the list does not scroll while turning the dial.
        onVerticalDragUpdate: (d) => drag(d.localPosition),
        child: SizedBox.square(
          dimension: size,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: value),
            duration: const Duration(milliseconds: 160),
            builder: (context, v, child) => CustomPaint(
              painter: _DialPainter(
                v,
                dark: Theme.of(context).brightness == Brightness.dark,
              ),
              child: child,
            ),
            child: Center(
              child: SizedBox(
                width: 170,
                height: 120,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    children: [
                      Text(
                        '${value.toStringAsFixed(1)}°',
                        style: type(68, weight: FontWeight.w300),
                      ),
                      Text(
                        value < 20
                            ? '制冷'
                            : value > 26
                            ? '制热'
                            : '舒适',
                        style: type(
                          15,
                          color: mutedOf(context),
                          weight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  final double value;
  final bool dark;
  _DialPainter(this.value, {required this.dark});
  @override
  void paint(Canvas c, Size s) {
    const start = TempDial.start, sweep = TempDial.sweep;
    final o = s.center(Offset.zero);
    final w = warmth(value), color = warmthColor(w);
    Offset at(double a, double r) => o + Offset(math.cos(a), math.sin(a)) * r;
    // Glass disc.
    final disc = Rect.fromCircle(center: o, radius: 96);
    c.drawOval(
      disc.inflate(6),
      Paint()
        ..color = color.withValues(alpha: .35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
    );
    c.drawOval(
      disc,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [Color(0xff343744), Color(0xff181920)]
              : const [Colors.white, Color(0xffe6eaf1)],
        ).createShader(disc),
    );
    c.drawOval(
      disc,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = Colors.white.withValues(alpha: dark ? .10 : .8),
    );
    // One tick per half degree.
    const n = 26;
    for (var i = 0; i <= n; i++) {
      final t = i / n, on = t <= w + .001, a = start + sweep * t;
      c.drawLine(
        at(a, i.isEven ? 139 : 142),
        at(a, 147),
        Paint()
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..color = on
              ? warmthColor(t)
              : (dark ? const Color(0xff484c5b) : const Color(0xffb6bdc9)),
      );
    }
    final ring = Rect.fromCircle(center: o, radius: 122);
    Paint band() => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round;
    c.drawArc(
      ring,
      start,
      sweep,
      false,
      band()..color = dark ? const Color(0xff2c2f3b) : const Color(0xffdde2ea),
    );
    if (w > 0) {
      c.drawArc(
        ring,
        start,
        sweep * w,
        false,
        band()
          ..shader = SweepGradient(
            endAngle: sweep,
            colors: [for (var i = 0; i <= 4; i++) warmthColor(i / 4)],
            // Leave room so the round cap does not wrap to the last colour.
            transform: const GradientRotation(start - .001),
          ).createShader(ring),
      );
      c.drawCircle(at(start, 122), 9, Paint()..color = warmthColor(0));
    }
    final knob = at(start + sweep * w, 122);
    c.drawCircle(
      knob,
      18,
      Paint()
        ..color = color.withValues(alpha: .7)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    c.drawCircle(knob, 14, Paint()..color = Colors.white);
    c.drawCircle(knob, 6, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.value != value || old.dark != dark;
}
