import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/app_state.dart';
import '../models/control_command.dart';
import 'climate_scene.dart';
import 'components.dart';
import 'control_pages.dart';
import 'design.dart';
import 'seat_page.dart';

const climateMin = 15.5, climateMax = 28.5;

double snapTemp(double v) =>
    ((v * 2).round() / 2).clamp(climateMin, climateMax).toDouble();

/// 0 is coldest, 1 is warmest.
double warmth(double temp) =>
    ((temp - climateMin) / (climateMax - climateMin)).clamp(0, 1);
Color warmthColor(double w) => w < .5
    ? Color.lerp(const Color(0xff3d8bff), const Color(0xffcfe2ee), w * 2)!
    : Color.lerp(const Color(0xffcfe2ee), const Color(0xffff8140), w * 2 - 1)!;

class ClimatePage extends StatelessWidget {
  final AppState state;
  const ClimatePage({super.key, required this.state});
  @override
  Widget build(BuildContext context) => _ClimateBody(state: state);
}

class _ClimateBody extends StatefulWidget {
  final AppState state;
  const _ClimateBody({required this.state});
  @override
  State<_ClimateBody> createState() => _ClimateState();
}

class _ClimateState extends State<_ClimateBody>
    with SingleTickerProviderStateMixin {
  final ruler = GlobalKey<TempRulerState>();
  double temp = 24;
  int duration = 15;
  bool sending = false;

  /// Air moves briefly after a change, then rests. Never loops.
  late final air = AnimationController.unbounded(vsync: this);
  double airEnd = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (airEnd == 0) blow();
  }

  void blow() {
    if (MediaQuery.disableAnimationsOf(context)) return;
    airEnd = air.value + 1.8;
    air.animateTo(airEnd, duration: const Duration(milliseconds: 3800));
  }

  @override
  void dispose() {
    air.dispose();
    super.dispose();
  }

  /// Buttons outrank a glide still in progress.
  void set(double v) {
    ruler.currentState?.settle(snapTemp(v));
    change(v);
  }

  void change(double v) {
    final next = snapTemp(v);
    if (next == temp) return;
    HapticFeedback.selectionClick();
    setState(() => temp = next);
    blow();
  }

  Future<void> send(bool on) async {
    if (sending) return;
    sending = true;
    // What is on screen now is what gets sent.
    ruler.currentState?.settle(temp);
    try {
      await runControl(
        context,
        widget.state,
        ControlCommand.climate(on, temp, duration),
      );
    } finally {
      sending = false;
    }
  }

  @override
  Widget build(BuildContext context) =>
      StateView(state: widget.state, builder: _page);

  Widget _page(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        title: Text('空调', style: type(19, weight: FontWeight.w600)),
      ),
      bottomNavigationBar: _actions(context),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    SizedBox(
                      height:
                          (box.maxHeight -
                                  374 *
                                      MediaQuery.textScalerOf(context).scale(1))
                              .clamp(48.0, 300.0),
                      child: OverflowBox(
                        maxWidth: MediaQuery.sizeOf(context).width,
                        minWidth: MediaQuery.sizeOf(context).width,
                        child: ClipRect(
                          child: ShaderMask(
                            blendMode: BlendMode.dstIn,
                            shaderCallback: (rect) => const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.white,
                                Colors.white,
                                Colors.transparent,
                              ],
                              stops: [0, .14, .72, 1],
                            ).createShader(rect),
                            child: SizedBox.expand(
                              child: FittedBox(
                                fit: BoxFit.cover,
                                alignment: const Alignment(0, -.15),
                                child: SizedBox(
                                  width: 390,
                                  child: CockpitScene(
                                    air: warmthColor(warmth(temp)),
                                    flow: air,
                                    strength: () => ((airEnd - air.value) / .4)
                                        .clamp(0.0, 1.0),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Center(child: _status(context)),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _step('降低温度', Icons.remove_rounded, temp - .5),
                        Expanded(
                          child: ExcludeSemantics(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    temp.toStringAsFixed(1),
                                    style: type(
                                      60,
                                      weight: FontWeight.w200,
                                    ).copyWith(letterSpacing: -3, height: 1.1),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: 10,
                                      left: 4,
                                    ),
                                    child: Text(
                                      '°C',
                                      style: type(
                                        20,
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        _step('升高温度', Icons.add_rounded, temp + .5),
                      ],
                    ),
                    const SizedBox(height: 4),
                    TempRuler(key: ruler, value: temp, onChanged: change),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _preset('强冷', Icons.ac_unit_rounded, climateMin),
                        const SizedBox(width: 10),
                        _preset('舒适', Icons.spa_outlined, 24),
                        const SizedBox(width: 10),
                        _preset('强热', Icons.wb_sunny_outlined, climateMax),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SoftCard(
                      padding: const EdgeInsets.fromLTRB(18, 8, 8, 8),
                      child: Row(
                        children: [
                          Text(
                            '时长',
                            style: type(14, color: colors.onSurfaceVariant),
                          ),
                          const SizedBox(width: 16),
                          for (final n in [10, 15, 20])
                            Expanded(child: _segment(n)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: _link(
                            '座椅',
                            '加热 · 通风',
                            Icons.airline_seat_recline_extra_rounded,
                            () => pushPage(
                              context,
                              SeatPage(state: widget.state),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _link(
                            '座舱通风',
                            '快速换气',
                            Icons.air_rounded,
                            widget.state.remoteBlocked
                                ? null
                                : () => runControl(
                                    context,
                                    widget.state,
                                    ControlCommand.ventilation(true),
                                  ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _status(BuildContext context) {
    final reading = widget.state.value('climateStatus', 'interiorTemp');
    final inside = double.tryParse(reading);
    final text = inside == null
        ? '车内温度待同步'
        : inside - temp > .4
        ? '车内 $reading°　降温至'
        : temp - inside > .4
        ? '车内 $reading°　升温至'
        : '车内 $reading°　保持在';
    final raw = widget.state.status['climateStatus'];
    final green = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xff3fd6a0)
        : const Color(0xff0b7f59);
    final running =
        raw is Map &&
        ['1', 'true'].contains('${raw['preClimateActive']}'.toLowerCase());
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (running) ...[
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: green, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Text('运行中　', style: type(14, color: green)),
        ],
        Flexible(
          child: Text(
            text,
            style: type(
              14,
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: .72),
            ),
          ),
        ),
      ],
    );
  }

  Widget _actions(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final blocked = widget.state.remoteBlocked;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.state.isDriving)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '车辆行驶中，暂不可操作',
                  style: type(12, color: colors.onSurfaceVariant),
                ),
              ),
            Row(
              children: [
                IconButton.filled(
                  tooltip: '关闭空调',
                  style: IconButton.styleFrom(
                    backgroundColor: colors.surfaceContainerHigh,
                    foregroundColor: colors.onSurface,
                    fixedSize: const Size(58, 58),
                  ),
                  onPressed: blocked ? null : () => send(false),
                  icon: const Icon(Icons.power_settings_new_rounded),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(58),
                    ),
                    onPressed: blocked ? null : () => send(true),
                    child: Text(
                      '开启空调 ${temp.toStringAsFixed(1)}° · $duration 分钟',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _step(String label, IconData icon, double to) => IconButton(
    tooltip: label,
    style: IconButton.styleFrom(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
      disabledBackgroundColor: Theme.of(
        context,
      ).colorScheme.surfaceContainerHigh.withValues(alpha: .45),
      foregroundColor: Theme.of(context).colorScheme.onSurface,
      fixedSize: const Size(56, 56),
    ),
    onPressed: to < climateMin || to > climateMax ? null : () => set(to),
    icon: Icon(icon, size: 24),
  );

  Widget _preset(String label, IconData icon, double value) {
    final on = temp == value;
    final color = warmthColor(warmth(value));
    return Expanded(
      child: Semantics(
        button: true,
        selected: on,
        label: '$label ${value.toStringAsFixed(1)} 度',
        excludeSemantics: true,
        onTap: () => set(value),
        child: PressScale(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => set(value),
            child: DecoratedBox(
              decoration: premiumSurface(
                context,
                radius: 18,
                accent: !on
                    ? null
                    : Theme.of(context).brightness == Brightness.dark
                    ? color
                    : Color.lerp(color, Colors.black, .2),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 11,
                  horizontal: 6,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    children: [
                      Icon(
                        icon,
                        size: 19,
                        // Pale mid tones need depth on white.
                        color: Theme.of(context).brightness == Brightness.dark
                            ? color
                            : Color.lerp(color, Colors.black, .32),
                      ),
                      const SizedBox(width: 7),
                      Text(label, style: type(14, weight: FontWeight.w500)),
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

  Widget _segment(int n) {
    final on = duration == n;
    final colors = Theme.of(context).colorScheme;
    void tap() => setState(() => duration = n);
    return Semantics(
      button: true,
      selected: on,
      label: '$n 分钟',
      excludeSemantics: true,
      onTap: tap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: tap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            color: colors.onSurface.withValues(alpha: on ? 1 : 0),
            borderRadius: BorderRadius.circular(15),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$n 分钟',
              style: type(
                14,
                color: on ? colors.surface : colors.onSurfaceVariant,
                weight: on ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _link(String title, String sub, IconData icon, VoidCallback? f) =>
      Opacity(
        opacity: f == null ? .4 : 1,
        child: PressScale(
          enabled: f != null,
          child: SoftCard(
            padding: EdgeInsets.zero,
            child: InkWell(
              onTap: f,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Icon(icon, size: 26),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: type(14, weight: FontWeight.w500)),
                          const SizedBox(height: 4),
                          Text(sub, style: type(12, color: mutedOf(context))),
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

/// Horizontal scale that slides under a fixed pointer. One tick per half degree.
class TempRuler extends StatefulWidget {
  final double value;
  final ValueChanged<double> onChanged;
  const TempRuler({super.key, required this.value, required this.onChanged});
  static const tick = 15.0;
  @override
  State<TempRuler> createState() => TempRulerState();
}

class TempRulerState extends State<TempRuler>
    with SingleTickerProviderStateMixin {
  late final pos = AnimationController.unbounded(
    vsync: this,
    value: widget.value,
  )..addListener(report);

  /// True while the finger, or the glide it started, is driving the value.
  bool own = false;

  /// Drop any drag or glide and rest at [value].
  void settle(double value) {
    pos.stop();
    glide(value, mine: false);
  }

  void report() {
    if (own && snapTemp(pos.value) != widget.value) {
      widget.onChanged(pos.value);
    }
  }

  void nudge(double by) {
    final next = snapTemp(widget.value + by);
    settle(next);
    widget.onChanged(next);
  }

  void glide(double to, {required bool mine}) {
    own = mine;
    final end = snapTemp(to);
    pos
        .animateTo(
          end,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        )
        .whenComplete(() {
          if (mounted && mine) own = false;
        });
  }

  @override
  void didUpdateWidget(TempRuler oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Anything the ruler did not report itself, a button say, takes over.
    if (widget.value != oldWidget.value &&
        widget.value != snapTemp(pos.value)) {
      glide(widget.value, mine: false);
    }
  }

  @override
  void dispose() {
    pos.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String text(double v) => '${snapTemp(v).toStringAsFixed(1)} 度';
    return Semantics(
      slider: true,
      label: '目标温度',
      value: text(widget.value),
      increasedValue: text(widget.value + .5),
      decreasedValue: text(widget.value - .5),
      onIncrease: () => nudge(.5),
      onDecrease: () => nudge(-.5),
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => glide(
            pos.value +
                (d.localPosition.dx - box.maxWidth / 2) / TempRuler.tick / 2,
            mine: true,
          ),
          onHorizontalDragStart: (_) {
            pos.stop();
            own = true;
          },
          onHorizontalDragUpdate: (d) {
            if (!own) return;
            pos.value = (pos.value - d.delta.dx / TempRuler.tick / 2).clamp(
              climateMin,
              climateMax,
            );
          },
          onHorizontalDragEnd: (d) {
            if (!own) return;
            glide(pos.value - d.velocity.pixelsPerSecond.dx / 900, mine: true);
          },
          child: SizedBox(
            height: 66,
            width: double.infinity,
            child: CustomPaint(
              painter: _RulerPainter(
                pos,
                ink: Theme.of(context).colorScheme.onSurface,
                muted: Theme.of(context).colorScheme.onSurfaceVariant,
                family: DefaultTextStyle.of(context).style.fontFamily,
                scaler: MediaQuery.textScalerOf(context),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  final Animation<double> pos;
  final Color ink, muted;
  final String? family;
  final TextScaler scaler;
  _RulerPainter(
    this.pos, {
    required this.ink,
    required this.muted,
    required this.family,
    required this.scaler,
  }) : super(repaint: pos);

  /// Pale mid tones need depth on a light page.
  Color tone(double v) {
    final color = warmthColor(warmth(v));
    return ink.computeLuminance() > .5
        ? color
        : Color.lerp(color, Colors.black, .32)!;
  }

  @override
  void paint(Canvas c, Size s) {
    c.clipRect(Offset.zero & s);
    c.translate(0, 2);
    final mid = s.width / 2;
    for (var v = climateMin; v <= climateMax; v += .5) {
      final x = mid + (v - pos.value) * 2 * TempRuler.tick;
      if (x < -20 || x > s.width + 20) continue;
      final edge = (1 - (x - mid).abs() / mid).clamp(0.0, 1.0);
      final fade = (edge / .14).clamp(0.0, 1.0);
      final near = (1 - (x - mid).abs() / 52).clamp(0.0, 1.0);
      final whole = v == v.roundToDouble();
      final color = tone(v);
      final h = (whole ? 18.0 : 11.0) + 14 * near;
      c.drawLine(
        Offset(x, 36 - h),
        Offset(x, 36),
        Paint()
          ..strokeWidth = whole ? 2.2 : 1.6
          ..strokeCap = StrokeCap.round
          ..color = Color.lerp(
            muted,
            color,
            .35 + .65 * near,
          )!.withValues(alpha: fade * (whole ? 1 : .7)),
      );
      if (whole && v.toInt().isEven && near < .35) {
        final p = TextPainter(
          text: TextSpan(
            text: '${v.toInt()}',
            style: TextStyle(
              fontFamily: family,
              fontSize: 12,
              color: muted.withValues(alpha: fade),
            ),
          ),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
        )..layout();
        p.paint(c, Offset(x - p.width / 2, 48));
        p.dispose();
      }
    }
    final color = tone(pos.value);
    c.drawLine(
      Offset(mid, 3),
      Offset(mid, 44),
      Paint()
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: .55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    c.drawLine(
      Offset(mid, 2),
      Offset(mid, 46),
      Paint()
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round
        ..color = ink,
    );
  }

  @override
  bool shouldRepaint(_RulerPainter o) =>
      o.ink != ink || o.muted != muted || o.scaler != scaler || o.pos != pos;
}
