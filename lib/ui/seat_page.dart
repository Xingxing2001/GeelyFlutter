import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../models/app_state.dart';
import '../models/control_command.dart';
import 'components.dart';
import 'control_pages.dart';
import 'design.dart';
import 'cabin_assets.dart';

enum SeatMode {
  heat('加热', Icons.local_fire_department_outlined, Color(0xffff5f1f)),
  vent('通风', Icons.air_rounded, Color(0xff2fb4ff)),
  massage('按摩', Icons.waves_rounded, Color(0xffa678ff));

  final String label;
  final IconData icon;
  final Color color;
  const SeatMode(this.label, this.icon, this.color);
}

/// Only targets present in the official protocol; null means no remote command.
String? seatTarget(SeatMode mode, int seat) => switch ((mode, seat)) {
  (SeatMode.heat, 0) => 'SH.11',
  (SeatMode.heat, 1) => 'SH.19',
  (SeatMode.vent, 0) => 'SV.11',
  _ => null,
};

class SeatPage extends StatelessWidget {
  final AppState state;
  const SeatPage({super.key, required this.state});
  @override
  Widget build(BuildContext context) => _SeatBody(state: state);
}

class _SeatBody extends StatefulWidget {
  final AppState state;
  const _SeatBody({required this.state});
  @override
  State<_SeatBody> createState() => _SeatPageState();
}

class _SeatPageState extends State<_SeatBody>
    with SingleTickerProviderStateMixin {
  late final pulse = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  );
  SeatMode mode = SeatMode.heat;
  int seat = 0;

  /// Chosen on this screen. Not a vehicle report.
  final levels = <String, int>{};

  /// Levels the vehicle confirmed while this screen is open.
  final sent = <String, int>{};
  static const names = ['主驾', '副驾'];

  int level(int s) => levels[seatTarget(mode, s)] ?? 0;
  void sync() {
    final active =
        (level(0) > 0 || level(1) > 0 || mode == SeatMode.massage) &&
        !MediaQuery.disableAnimationsOf(context);
    if (!active) {
      pulse.stop();
    } else if (!pulse.isAnimating) {
      pulse.repeat();
    }
  }

  void change(VoidCallback f) {
    setState(f);
    sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    sync();
  }

  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      StateView(state: widget.state, builder: (context) => _page(context));
  Widget _page(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final target = seatTarget(mode, seat);
    final current = level(seat);
    return AppPage(
      title: '座椅',
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final controlsHeight = 388 + (textScale - 1).clamp(0, 2) * 170;
            final modelHeight = (constraints.maxHeight - controlsHeight).clamp(
              100.0,
              430.0,
            );
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: modelHeight,
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: 1184 / 1312,
                        child: SeatCabin(
                          selected: seat,
                          mode: mode,
                          levels: [level(0), level(1)],
                          pulse: pulse,
                          onSelect: (s) => change(() => seat = s),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (var s = 0; s < 2; s++) ...[
                        if (s > 0) const SizedBox(width: 10),
                        Expanded(
                          child: _choice(
                            selected: s == seat,
                            color: const Color(0xff2998ff),
                            label: '${names[s]}座椅',
                            onTap: () => change(() => seat = s),
                            child: Text(
                              names[s],
                              style: type(14, weight: FontWeight.w500),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (final m in [SeatMode.heat, SeatMode.vent]) ...[
                        if (m != SeatMode.heat) const SizedBox(width: 10),
                        Expanded(
                          child: _choice(
                            selected: m == mode,
                            color: m.color,
                            label: '座椅${m.label}',
                            onTap: () => change(() => mode = m),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  m.icon,
                                  size: 22,
                                  color: m == mode
                                      ? m.color
                                      : colors.onSurfaceVariant,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  m.label,
                                  style: type(14, weight: FontWeight.w500),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (target == null)
                    InfoBanner(
                      mode == SeatMode.massage
                          ? '暂不支持远程按摩。吉利远程接口没有提供该功能，画面仅为效果展示，请在车内中控屏操作。'
                          : '副驾座椅不支持远程通风，可切换到主驾。',
                    )
                  else ...[
                    Text(
                      '${names[seat]}${mode.label}挡位${current > 0
                          ? sent[target] == current
                                ? ' · 已设置 $current 挡'
                                : ' · 预览 $current 挡'
                          : ''}',
                      style: type(16, weight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (var i = 0; i <= 3; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(
                            child: _choice(
                              selected: i == current,
                              color: mode.color,
                              label: i == 0 ? '关闭' : '$i 挡',
                              onTap: () => change(() => levels[target] = i),
                              child: Column(
                                children: [
                                  SizedBox(
                                    height: 24,
                                    child: i == 0
                                        ? Icon(
                                            Icons.power_settings_new_rounded,
                                            size: 22,
                                            color: colors.onSurfaceVariant,
                                          )
                                        : Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              for (var b = 1; b <= 3; b++)
                                                Container(
                                                  width: 5,
                                                  height: 6.0 + b * 5,
                                                  margin:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: b <= i
                                                        ? mode.color
                                                        : colors.outlineVariant,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          3,
                                                        ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(i == 0 ? '关闭' : '$i 挡', style: type(13)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: widget.state.remoteBlocked
                          ? null
                          : () async {
                              setState(() => sent.remove(target));
                              final done = await runControl(
                                context,
                                widget.state,
                                ControlCommand.seat(target, current),
                              );
                              if (done && mounted) {
                                setState(() => sent[target] = current);
                              }
                            },
                      child: Text(
                        current == 0
                            ? '关闭${names[seat]}${mode.label}'
                            : '开启${names[seat]}${mode.label} $current 挡',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      current == 0 ? '选择挡位后确认' : '运行 15 分钟后自动关闭',
                      textAlign: TextAlign.center,
                      style: type(12, color: colors.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _choice({
    required bool selected,
    required Color color,
    required String label,
    required VoidCallback onTap,
    required Widget child,
  }) => Semantics(
    button: true,
    selected: selected,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 8),
        constraints: const BoxConstraints(minHeight: 48),
        alignment: Alignment.center,
        decoration: premiumSurface(
          context,
          radius: 18,
          accent: selected ? color : null,
        ),
        child: child,
      ),
    ),
  );
}

/// Seat geometry and hit regions share a fixed canvas so effects stay aligned.
class SeatCabin extends StatelessWidget {
  final int selected;
  final SeatMode mode;
  final List<int> levels;
  final Animation<double> pulse;
  final ValueChanged<int> onSelect;
  const SeatCabin({
    super.key,
    required this.selected,
    required this.mode,
    required this.levels,
    required this.pulse,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1184 / 1312,
    child: LayoutBuilder(
      builder: (context, box) => Stack(
        fit: StackFit.expand,
        children: [
          Image(image: seatModel, fit: BoxFit.fill, excludeFromSemantics: true),
          for (var s = 0; s < 2; s++)
            Positioned(
              left: box.maxWidth * (s == 0 ? .16 : .56),
              top: box.maxHeight * .31,
              width: box.maxWidth * .28,
              height: box.maxHeight * .30,
              child: Semantics(
                button: true,
                selected: s == selected,
                label: s == 0 ? '选择主驾座椅' : '选择副驾座椅',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSelect(s),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(28),
                          gradient: RadialGradient(
                            radius: .85,
                            colors: [
                              (levels[s] > 0
                                      ? mode.color
                                      : const Color(0xff2998ff))
                                  .withValues(
                                    alpha: s == selected
                                        ? .36
                                        : levels[s] > 0
                                        ? .22
                                        : 0,
                                  ),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                      if (levels[s] > 0)
                        IgnorePointer(
                          child: RepaintBoundary(
                            child: AnimatedBuilder(
                              animation: pulse,
                              builder: (_, _) => CustomPaint(
                                painter: _SeatFx(mode, levels[s], pulse.value),
                              ),
                            ),
                          ),
                        ),
                      Center(
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: s == selected
                                ? const Color(0xff187eea)
                                : const Color(0xcc252d3b),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: .35),
                            ),
                          ),
                          child: Icon(mode.icon, color: Colors.white, size: 22),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _SeatFx extends CustomPainter {
  final SeatMode mode;
  final int level;
  final double t;
  _SeatFx(this.mode, this.level, this.t);
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 690, s.height / 1260);
    c.translate(-80, 0);
    final light = Color.lerp(mode.color, Colors.white, .75)!;
    Paint line(double a, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2)
      ..color = light.withValues(alpha: a.clamp(0, 1));
    switch (mode) {
      case SeatMode.heat:
        for (var i = -1; i <= 1; i++) {
          final rise = (t + (i + 1) / 3) % 1;
          final y = 800 - rise * 170;
          final p = Path()..moveTo(425.0 + i * 62, y);
          for (var j = 1; j <= 18; j++) {
            p.lineTo(425 + i * 62 + math.sin(j * .62) * 13, y - j * 8);
          }
          c.drawPath(p, line(math.sin(rise * math.pi) * .9, 7));
        }
      case SeatMode.vent:
        for (var i = 0; i < 6 + level * 4; i++) {
          final go = (t * 1.5 + i * .37) % 1;
          final from = Offset(330 + (i * 53) % 190, 560 + (i * 89) % 230);
          final dir = Offset((from.dx - 425) * .5, -90);
          c.drawLine(
            from + dir * go,
            from + dir * (go + .4),
            line(math.sin(go * math.pi) * .9, 6),
          );
        }
      case SeatMode.massage:
        for (final y in [570.0, 680.0, 790.0]) {
          for (var i = 0; i < 2; i++) {
            final grow = (t + i / 2 + y / 400) % 1;
            for (final dx in [-54.0, 54.0]) {
              c.drawCircle(
                Offset(425 + dx, y),
                6 + grow * 44,
                line((1 - grow) * .8, 4),
              );
            }
          }
        }
    }
  }

  @override
  bool shouldRepaint(_SeatFx o) =>
      o.mode != mode || o.level != level || o.t != t;
}
