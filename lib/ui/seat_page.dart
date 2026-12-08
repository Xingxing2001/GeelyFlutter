import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../models/app_state.dart';
import '../models/control_command.dart';
import 'components.dart';
import 'control_pages.dart';
import 'design.dart';

enum SeatMode {
  heat('加热', Icons.local_fire_department_outlined, Color(0xffff7a2f)),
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

class SeatPage extends StatefulWidget {
  final AppState state;
  const SeatPage({super.key, required this.state});
  @override
  State<SeatPage> createState() => _SeatPageState();
}

class _SeatPageState extends State<SeatPage>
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
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Container(
            height: 330,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: const RadialGradient(
                center: Alignment(0, .1),
                radius: .95,
                colors: [Color(0xff303342), Color(0xff14151c)],
              ),
            ),
            child: Row(
              children: [
                for (var s = 0; s < 2; s++)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: s == seat,
                      label: '${names[s]}座椅',
                      excludeSemantics: true,
                      onTap: () => change(() => seat = s),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => change(() => seat = s),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 24, 10, 14),
                          child: Column(
                            children: [
                              Expanded(
                                child: AnimatedOpacity(
                                  duration: const Duration(milliseconds: 200),
                                  opacity: s == seat ? 1 : .72,
                                  child: RepaintBoundary(
                                    child: AnimatedBuilder(
                                      animation: pulse,
                                      builder: (_, _) => CustomPaint(
                                        size: Size.infinite,
                                        painter: SeatPainter(
                                          mode: mode,
                                          level: mode == SeatMode.massage
                                              ? (s == seat ? 1 : 0)
                                              : level(s),
                                          t: pulse.value,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: s == seat
                                      ? Colors.white.withValues(alpha: .16)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  seatTarget(mode, s) == null || level(s) == 0
                                      ? (mode == SeatMode.massage && s == seat
                                            ? '${names[s]} · 效果展示'
                                            : names[s])
                                      : sent[seatTarget(mode, s)] == level(s)
                                      ? '${names[s]} · ${level(s)} 挡'
                                      : '${names[s]} · 预览 ${level(s)} 挡',
                                  style: type(
                                    13,
                                    color: Colors.white,
                                    weight: FontWeight.w500,
                                  ),
                                ),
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
          const SizedBox(height: 18),
          Row(
            children: [
              for (final m in SeatMode.values) ...[
                if (m != SeatMode.heat) const SizedBox(width: 10),
                Expanded(
                  child: _choice(
                    selected: m == mode,
                    color: m.color,
                    label: '座椅${m.label}',
                    onTap: () => change(() => mode = m),
                    child: Column(
                      children: [
                        Icon(
                          m.icon,
                          size: 26,
                          color: m == mode ? m.color : colors.onSurfaceVariant,
                        ),
                        const SizedBox(height: 8),
                        Text(m.label, style: type(14, weight: FontWeight.w500)),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 24),
          if (target == null)
            InfoBanner(
              mode == SeatMode.massage
                  ? '暂不支持远程按摩。吉利远程接口没有提供该功能，画面仅为效果展示，请在车内中控屏操作。'
                  : '副驾座椅不支持远程通风，可切换到主驾。',
            )
          else ...[
            Text(
              '${names[seat]}${mode.label}挡位',
              style: type(16, weight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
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
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      for (var b = 1; b <= 3; b++)
                                        Container(
                                          width: 5,
                                          height: 6.0 + b * 5,
                                          margin: const EdgeInsets.symmetric(
                                            horizontal: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: b <= i
                                                ? mode.color
                                                : colors.outlineVariant,
                                            borderRadius: BorderRadius.circular(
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
            const SizedBox(height: 22),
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
            const SizedBox(height: 12),
            Text(
              current == 0 ? '选好挡位后点按钮发送到车辆' : '运行 15 分钟后自动关闭，点按钮后才会发送到车辆',
              textAlign: TextAlign.center,
              style: type(12, color: colors.onSurfaceVariant),
            ),
          ],
        ],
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
        padding: const EdgeInsets.symmetric(vertical: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            color.withValues(alpha: selected ? .16 : 0),
            Theme.of(context).colorScheme.surfaceContainerLow,
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            width: 1.5,
            color: selected ? color : Colors.transparent,
          ),
        ),
        child: child,
      ),
    ),
  );
}

/// Front view of a leather seat in a 100 x 150 box, with the active effect.
class SeatPainter extends CustomPainter {
  final SeatMode mode;
  final int level;
  final double t;
  SeatPainter({required this.mode, required this.level, required this.t});

  @override
  void paint(Canvas c, Size size) {
    final k = math.min(size.width / 104, size.height / 152);
    c.translate(size.width / 2 - 50 * k, (size.height - 150 * k) / 2);
    c.scale(k);
    final color = mode.color;
    final power = level / 3;
    if (level > 0) {
      c.drawOval(
        const Rect.fromLTWH(14, 24, 72, 112),
        Paint()
          ..color = color.withValues(
            alpha: power * (.34 + .1 * math.sin(t * 2 * math.pi)),
          )
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
      );
    }
    Paint leather(Rect r, List<int> tones) => Paint()
      ..shader = LinearGradient(
        colors: [for (final v in tones) Color(v)],
      ).createShader(r);
    const outer = [0xff23252f, 0xff5b6072, 0xff474b5b, 0xff5b6072, 0xff23252f];
    const inner = [0xff3a3d4b, 0xff6e7386, 0xff3a3d4b];
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7
      ..color = const Color(0x66b9c0d6);

    c.drawOval(
      const Rect.fromLTWH(8, 138, 84, 12),
      Paint()
        ..color = const Color(0x99000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    final post = Paint()
      ..color = const Color(0xff9299ac)
      ..strokeWidth = 2;
    c.drawLine(const Offset(43, 16), const Offset(43, 28), post);
    c.drawLine(const Offset(57, 16), const Offset(57, 28), post);
    const headRect = Rect.fromLTWH(33, 0, 34, 21);
    final head = RRect.fromRectAndRadius(headRect, const Radius.circular(9));
    c.drawRRect(head, leather(headRect, outer));
    c.drawRRect(head, edge);

    final back = Path()
      ..moveTo(34, 25)
      ..quadraticBezierTo(50, 21, 66, 25)
      ..cubicTo(80, 28, 84, 42, 82, 58)
      ..cubicTo(80, 70, 88, 84, 84, 106)
      ..quadraticBezierTo(50, 114, 16, 106)
      ..cubicTo(12, 84, 20, 70, 18, 58)
      ..cubicTo(16, 42, 20, 28, 34, 25)
      ..close();
    c.drawPath(back, leather(back.getBounds(), outer));
    c.drawPath(back, edge);
    final panel = Path()
      ..moveTo(36, 31)
      ..quadraticBezierTo(50, 28, 64, 31)
      ..cubicTo(70, 50, 66, 70, 71, 101)
      ..quadraticBezierTo(50, 106, 29, 101)
      ..cubicTo(34, 70, 30, 50, 36, 31)
      ..close();
    final cushion = Path()
      ..moveTo(20, 108)
      ..quadraticBezierTo(50, 102, 80, 108)
      ..cubicTo(88, 114, 94, 128, 93, 136)
      ..quadraticBezierTo(92, 145, 80, 145)
      ..quadraticBezierTo(50, 149, 20, 145)
      ..quadraticBezierTo(8, 145, 7, 136)
      ..cubicTo(6, 128, 12, 114, 20, 108)
      ..close();
    final pad = Path()
      ..moveTo(32, 110)
      ..quadraticBezierTo(50, 107, 68, 110)
      ..lineTo(75, 139)
      ..quadraticBezierTo(50, 143, 25, 139)
      ..close();

    void insert(Path p) {
      final r = p.getBounds();
      c.drawPath(p, leather(r, inner));
      c.save();
      c.clipPath(p);
      if (level > 0) {
        c.drawRect(
          r,
          Paint()
            ..shader = RadialGradient(
              radius: .8,
              colors: [
                color.withValues(alpha: .25 + .55 * power),
                color.withValues(alpha: .08 + .2 * power),
              ],
            ).createShader(r),
        );
      }
      final stitch = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7
        ..color = const Color(0x55101118);
      // Diamond quilting.
      for (var d = -200.0; d < 260; d += 9) {
        c.drawLine(Offset(d, r.top), Offset(d + r.height, r.bottom), stitch);
        c.drawLine(Offset(d, r.top), Offset(d - r.height, r.bottom), stitch);
      }
      c.restore();
      c.drawPath(p, edge);
    }

    insert(panel);
    c.drawPath(cushion, leather(cushion.getBounds(), outer));
    c.drawPath(cushion, edge);
    insert(pad);
    if (level > 0) _effect(c, color);
  }

  void _effect(Canvas c, Color color) {
    Paint stroke(double alpha) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..color = Color.lerp(
        color,
        Colors.white,
        .55,
      )!.withValues(alpha: alpha.clamp(0, 1));
    switch (mode) {
      case SeatMode.heat:
        for (var i = -1; i <= 1; i++) {
          final rise = (t + (i + 1) / 3) % 1;
          final y0 = 98 - rise * 34;
          final p = Path()..moveTo(50.0 + i * 11, y0);
          for (var j = 1; j <= 12; j++) {
            p.lineTo(50 + i * 11 + math.sin(j * .9) * 2.4, y0 - j * 2);
          }
          c.drawPath(p, stroke(math.sin(rise * math.pi)));
        }
      case SeatMode.vent:
        for (var i = 0; i < 4 + level * 3; i++) {
          final go = (t * 1.5 + i * .37) % 1;
          final from = Offset(50 + ((i * 7) % 26) - 13.0, 44 + (i * 17) % 54.0);
          final dir = Offset((from.dx - 50) * .5, -10);
          c.drawLine(
            from + dir * go,
            from + dir * (go + .35),
            stroke(math.sin(go * math.pi)),
          );
        }
      case SeatMode.massage:
        for (final y in [46.0, 66.0, 86.0]) {
          for (var i = 0; i < 2; i++) {
            final grow = (t + i / 2 + y / 60) % 1;
            for (final dx in [-9.0, 9.0]) {
              c.drawCircle(Offset(50 + dx, y), 1 + grow * 8, stroke(1 - grow));
            }
          }
        }
    }
  }

  @override
  bool shouldRepaint(SeatPainter old) =>
      old.mode != mode || old.level != level || old.t != t;
}
