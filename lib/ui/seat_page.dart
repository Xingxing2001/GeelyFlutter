import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../models/app_state.dart';
import '../models/control_command.dart';
import 'components.dart';
import 'control_pages.dart';
import 'design.dart';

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
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          SizedBox(
            height: (MediaQuery.sizeOf(context).height * .44).clamp(
              260.0,
              400.0,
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
                          padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
                          child: Column(
                            children: [
                              Expanded(
                                child: AnimatedOpacity(
                                  duration: const Duration(milliseconds: 200),
                                  opacity: s == seat ? 1 : .78,
                                  child: SeatPicture(
                                    mode: mode,
                                    level: mode == SeatMode.massage
                                        ? (s == seat ? 1 : 0)
                                        : level(s),
                                    mirrored: s == 1,
                                    pulse: pulse,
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
                                      ? Theme.of(context).colorScheme.onSurface
                                            .withValues(alpha: .1)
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
                                  style: type(13, weight: FontWeight.w500),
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

/// The owner's seat, lit from within while the chosen level is above zero.
class SeatPicture extends StatelessWidget {
  final SeatMode mode;
  final int level;
  final bool mirrored;
  final Animation<double> pulse;
  const SeatPicture({
    super.key,
    required this.mode,
    required this.level,
    required this.mirrored,
    required this.pulse,
  });
  static Widget _image(String name, {Color? color}) => Image.asset(
    'assets/images/cabin/$name.webp',
    cacheWidth: 690,
    fit: BoxFit.fill,
    color: color,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
  );
  @override
  Widget build(BuildContext context) => Center(
    child: AspectRatio(
      aspectRatio: 690 / 1260,
      child: Transform.flip(
        flipX: mirrored,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _image(
              Theme.of(context).brightness == Brightness.dark
                  ? 'seat'
                  : 'seat_day',
            ),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 320),
              opacity: const [0.0, .5, .75, 1.0][level],
              child: _image('seat_glow', color: mode.color),
            ),
            if (level > 0)
              RepaintBoundary(
                child: AnimatedBuilder(
                  animation: pulse,
                  builder: (_, _) =>
                      CustomPaint(painter: _SeatFx(mode, level, pulse.value)),
                ),
              ),
          ],
        ),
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
