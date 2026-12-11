import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../models/app_state.dart';

/// Paints of the 星越 L 东方曜 range, approximated for the screen.
const carPaints = <String, Color>{
  '极光银': Color(0xffc3c8ce),
  '月银': Color(0xffb4bac1),
  '牡蛎白': Color(0xffe6e2d8),
  '皓月白': Color(0xfff2f4f5),
  '墨玉黑': Color(0xff15171b),
  '玄武灰': Color(0xff4e5358),
  '远黛磨砂灰': Color(0xff6d737a),
  '东方青': Color(0xff3f7a78),
  '莫高蓝': Color(0xff1f4b8f),
  '翠羽蓝': Color(0xff1d6f88),
};

/// Null keeps the paint of the photograph.
Color? paintFor(dynamic name) {
  final s = '${name ?? ''}'.trim();
  if (s.isEmpty) return null;
  for (final e in carPaints.entries) {
    if (s.contains(e.key)) return e.value;
  }
  // Last character wins: 蓝灰 is a grey, 灰蓝 is a blue.
  const base = {
    '白': Color(0xfff0f2f3),
    '黑': Color(0xff15171b),
    '灰': Color(0xff5a5f65),
    '银': Color(0xffbcc2c8),
    '蓝': Color(0xff1f4b8f),
    '青': Color(0xff3f7a78),
    '绿': Color(0xff2f5d4a),
    '红': Color(0xff9c2028),
    '金': Color(0xffb59a6a),
    '紫': Color(0xff54477a),
  };
  Color? found;
  for (final ch in s.split('')) {
    found = base[ch] ?? found;
  }
  return found;
}

/// What the car should look like. Unknown reports are drawn as closed and off.
class CarLook {
  final Color? paint;

  /// Unlocked cars greet with a soft glow of the lamps.
  final bool lights, hood, trunk, unlocked, frontDoor, rearDoor;
  final double frontWindow, rearWindow;
  const CarLook({
    this.paint,
    this.lights = false,
    this.hood = false,
    this.trunk = false,
    this.unlocked = false,
    this.frontDoor = false,
    this.rearDoor = false,
    this.frontWindow = 0,
    this.rearWindow = 0,
  });

  static Color? paintForVehicle(AppState state, Map<String, dynamic> car) {
    final raw = state.garage.data['carAppearance']?[car['vin']];
    if (raw is Map && raw.containsKey('paint')) {
      final value = raw['paint'];
      return value is int && value >= 0 && value <= 0xffffffff
          ? Color(value)
          : null;
    }
    return paintFor(car['colorName']);
  }

  static CarLook actual(AppState state) {
    dynamic read(String group, String key) {
      final g = state.status[group];
      return g is Map ? g[key] : null;
    }

    bool on(String group, String key) =>
        ['1', 'true'].contains('${read(group, key)}'.toLowerCase());
    double window(String key) {
      final v = double.tryParse('${read('climateStatus', key)}');
      return v == null || !v.isFinite || v <= 0 || v > 100
          ? 0
          : math.max(.25, v / 100);
    }

    return CarLook(
      paint: paintFor(state.colorName),
      lights: on('runningStatus', 'loBeam') || on('runningStatus', 'hiBeam'),
      hood: on('drivingSafetyStatus', 'engineHoodOpenStatus'),
      trunk: on('drivingSafetyStatus', 'trunkOpenStatus'),
      unlocked: state.locked == false,
      frontDoor: on('drivingSafetyStatus', 'doorOpenStatusDriver'),
      rearDoor: on('drivingSafetyStatus', 'doorOpenStatusDriverRear'),
      frontWindow: window('winPosDriver'),
      rearWindow: window('winPosDriverRear'),
    );
  }

  /// The real state, in the paint the owner chose.
  static CarLook of(AppState state) {
    final real = actual(state), view = state.carAppearance;
    if (!view.containsKey('paint')) return real;
    final paint = view['paint'];
    return CarLook(
      paint: paint is int && paint >= 0 && paint <= 0xffffffff
          ? Color(paint)
          : null,
      lights: real.lights,
      hood: real.hood,
      trunk: real.trunk,
      unlocked: real.unlocked,
      frontDoor: real.frontDoor,
      rearDoor: real.rearDoor,
      frontWindow: real.frontWindow,
      rearWindow: real.rearWindow,
    );
  }
}

/// Things the car reports as left open, in plain words.
List<String> openParts(AppState state) {
  dynamic read(String group, String key) {
    final g = state.status[group];
    return g is Map ? g[key] : null;
  }

  bool on(String key) => [
    '1',
    'true',
  ].contains('${read('drivingSafetyStatus', key)}'.toLowerCase());
  bool window(String key) {
    final v = double.tryParse('${read('climateStatus', key)}');
    return v != null && v.isFinite && v > 0 && v <= 100;
  }

  return [
    if (on('engineHoodOpenStatus')) '引擎盖',
    if (on('trunkOpenStatus')) '后备厢',
    if ([
      'doorOpenStatusDriver',
      'doorOpenStatusPassenger',
      'doorOpenStatusDriverRear',
      'doorOpenStatusPassengerRear',
    ].any(on))
      '车门',
    if ([
      'winPosDriver',
      'winPosPassenger',
      'winPosDriverRear',
      'winPosPassengerRear',
    ].any(window))
      '车窗',
  ];
}

/// Bumped when the vehicle confirms a flash command, so the picture flashes too.
final carFlash = ValueNotifier<({String vin, DateTime at})?>(null);

/// Layered photograph of the car. Only the driver's side is visible.
class CarView extends ImplicitlyAnimatedWidget {
  final CarLook look;
  final String? flashVin;
  const CarView(
    this.look, {
    super.key,
    this.flashVin,
    super.duration = const Duration(milliseconds: 700),
    super.curve = Curves.easeInOutCubic,
  });
  @override
  AnimatedWidgetBaseState<CarView> createState() => _CarViewState();
}

class _CarViewState extends AnimatedWidgetBaseState<CarView> {
  Tween<double>? _lights, _hood, _trunk, _front, _rear, _doorF, _doorR;
  ColorTween? _paint;
  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    Tween<double> t(dynamic v) => Tween<double>(begin: v as double);
    Tween<double>? go(Tween<double>? tween, double to) =>
        visitor(tween, to, t) as Tween<double>?;
    final l = widget.look;
    _lights = go(
      _lights,
      l.lights
          ? 1
          : l.unlocked
          ? .5
          : 0,
    );
    _hood = go(_hood, l.hood ? 1 : 0);
    _trunk = go(_trunk, l.trunk ? 1 : 0);
    _doorF = go(_doorF, l.frontDoor ? 1 : 0);
    _doorR = go(_doorR, l.rearDoor ? 1 : 0);
    _front = go(_front, l.frontWindow);
    _rear = go(_rear, l.rearWindow);
    _paint =
        visitor(
              _paint,
              l.paint ?? Colors.transparent,
              (dynamic v) => ColorTween(begin: v as Color),
            )
            as ColorTween?;
  }

  static Widget _layer(String name) => Image.asset(
    'assets/images/car/$name.png',
    width: 720,
    height: 342,
    fit: BoxFit.fill,
    filterQuality: FilterQuality.medium,
    gaplessPlayback: true,
    excludeFromSemantics: true,
  );

  @override
  Widget build(BuildContext context) {
    double v(Tween<double>? t) => t?.evaluate(animation) ?? 0;
    final paint = _paint?.evaluate(animation) ?? Colors.transparent;
    final body = paint.a == 0 ? const Color(0xff6f7276) : paint.withAlpha(255);
    Widget glass(Path Function() shape, double open) => ClipPath(
      clipper: _Shape(shape),
      child: Transform.translate(
        offset: Offset(0, open * 62),
        child: _layer('glass'),
      ),
    );
    final skin = [
      _layer('cabin'),
      glass(_frontWindow, v(_front)),
      glass(_rearWindow, v(_rear)),
      _layer('body'),
      if (paint.a > .01)
        Opacity(
          opacity: paint.a,
          child: ColorFiltered(
            colorFilter: paintFilter(body),
            child: _layer('paint'),
          ),
        ),
    ];
    return FittedBox(
      child: SizedBox(
        width: 720,
        height: 342,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            _layer('shadow'),
            if (v(_trunk) > .01)
              Positioned.fill(
                child: CustomPaint(painter: _TrunkPainter(v(_trunk), body)),
              ),
            Positioned.fill(
              key: const ValueKey('ground'),
              child: _Headlights(
                v(_lights),
                ground: true,
                vin: widget.flashVin,
              ),
            ),
            ...skin,
            for (final (door, t) in [
              (_CarDoor.rear, v(_doorR)),
              (_CarDoor.front, v(_doorF)),
            ])
              if (t > .01) ...[
                Positioned.fill(
                  child: CustomPaint(painter: _DoorwayPainter(door, t)),
                ),
                Transform(
                  transform: door.matrix(t),
                  child: ClipPath(
                    clipper: _Shape(door.outline),
                    child: SizedBox(
                      width: 720,
                      height: 342,
                      child: Stack(children: skin),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: CustomPaint(painter: _DoorEdgePainter(door, t)),
                ),
              ],
            if (v(_hood) > .01)
              Positioned.fill(
                child: CustomPaint(painter: _HoodPainter(v(_hood), body)),
              ),
            Positioned.fill(
              key: const ValueKey('lamps'),
              child: _Headlights(v(_lights), vin: widget.flashVin),
            ),
          ],
        ),
      ),
    );
  }
}

/// Luminance of the paint layer times the colour, plus a clear-coat sheen.
ColorFilter paintFilter(Color c) {
  final bright = c.computeLuminance();
  final gain = 1.25 + bright * .45;
  final sheen = bright < .05 ? .22 : .08;
  return ColorFilter.matrix([
    c.r * gain + sheen, 0, 0, 0, 0, //
    0, c.g * gain + sheen, 0, 0, 0,
    0, 0, c.b * gain + sheen, 0, 0,
    0, 0, 0, 1, 0,
  ]);
}

// Slightly larger than the holes in the body layer, which trims the edge.
Path _frontWindow() => Path()
  ..addPolygon(const [
    Offset(464, 122),
    Offset(474, 78),
    Offset(484, 60),
    Offset(505, 59),
    Offset(518, 104),
    Offset(522, 122),
  ], true);
Path _rearWindow() => Path()
  ..addPolygon(const [
    Offset(512, 60),
    Offset(549, 70),
    Offset(563, 122),
    Offset(526, 122),
    Offset(519, 92),
  ], true);

class _Shape extends CustomClipper<Path> {
  final Path Function() shape;
  const _Shape(this.shape);
  @override
  Path getClip(Size size) => shape();
  @override
  bool shouldReclip(_Shape old) => old.shape != shape;
}

Path _poly(List<Offset> p) => Path()..addPolygon(p, true);

/// The two doors on the visible side. Hinged at the front, they swing towards
/// the viewer, so the panel is stretched about its hinge.
enum _CarDoor {
  front(466, 541, 606, [
    Offset(460, 114),
    Offset(466, 92),
    Offset(473, 72),
    Offset(482, 59),
    Offset(495, 56),
    Offset(508, 58),
    Offset(519, 90),
    Offset(528, 121),
    Offset(536, 134),
    Offset(541, 160),
    Offset(541, 192),
    Offset(536, 238),
    Offset(533, 253),
    Offset(476, 259),
    Offset(468, 240),
    Offset(472, 190),
    Offset(470, 160),
    Offset(465, 136),
  ]),
  rear(532, 592, 622, [
    Offset(528, 121),
    Offset(520, 92),
    Offset(511, 59),
    Offset(530, 62),
    Offset(550, 69),
    Offset(560, 96),
    Offset(567, 122),
    Offset(578, 127),
    Offset(583, 152),
    Offset(581, 180),
    Offset(578, 206),
    Offset(574, 230),
    Offset(537, 249),
    Offset(541, 192),
    Offset(541, 160),
    Offset(536, 134),
  ]);

  final double hinge, edge, swung;
  final List<Offset> points;
  const _CarDoor(this.hinge, this.edge, this.swung, this.points);

  Path outline() => Path()..addPolygon(points, true);
  static const top = 56.0, bottom = 258.0;
  double edgeX(double t) => edge + (swung - edge) * t;
  double edgeTop(double t) => top - 7 * t;
  double edgeBottom(double t) => bottom + 19 * t;

  /// Projective map of the closed panel onto the opened one.
  Matrix4 matrix(double t) {
    // Edge height grows as it nears the camera; the hinge stays put.
    final k = (bottom - top) / (edgeBottom(t) - edgeTop(t));
    final w = edge - hinge, x1 = edgeX(t);
    // In hinge-relative coordinates: x' = a x / (1 + g x), y' = (y + c x) / (1 + g x)
    final g = (k - 1) / w;
    final a = (x1 - hinge) * k / w;
    final c = (edgeTop(t) - top) * k / w;
    final m = Matrix4.identity()
      ..setEntry(0, 0, a)
      ..setEntry(1, 0, c)
      ..setEntry(3, 0, g);
    return Matrix4.translationValues(hinge, top, 0)
      ..multiply(m)
      ..multiply(Matrix4.translationValues(-hinge, -top, 0));
  }

  Offset map(Offset p, double t) => MatrixUtils.transformPoint(matrix(t), p);
}

/// Dark opening behind a door, and the shadow the door throws.
class _DoorwayPainter extends CustomPainter {
  final _CarDoor door;
  final double t;
  _DoorwayPainter(this.door, this.t);
  @override
  void paint(Canvas c, Size s) {
    c.drawPath(
      door.outline(),
      Paint()..color = const Color(0xff0c0d10).withValues(alpha: t),
    );
    c.drawPath(
      Path()..addPolygon([
        for (final p in door.points) door.map(p, t) + Offset(16 * t, 6 * t),
      ], true),
      Paint()
        ..color = Colors.black.withValues(alpha: .75 * t)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
  }

  @override
  bool shouldRepaint(_DoorwayPainter o) => o.t != t || o.door != door;
}

/// Thickness of the door along its free edge.
class _DoorEdgePainter extends CustomPainter {
  final _CarDoor door;
  final double t;
  _DoorEdgePainter(this.door, this.t);
  @override
  void paint(Canvas c, Size s) {
    final line = [
      for (final p
          in door == _CarDoor.front
              ? door.points.sublist(6, 13)
              : door.points.sublist(4, 12))
        door.map(p, t),
    ];
    c.drawPath(
      Path()..addPolygon([
        ...line,
        for (final p in line.reversed) p + Offset(10 * t, 2 * t),
      ], true),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xffd6d9de), Color(0xff5b5f67), Color(0xff1b1d21)],
        ).createShader(Rect.fromPoints(line.first, line.last).inflate(8)),
    );
  }

  @override
  bool shouldRepaint(_DoorEdgePainter o) => o.t != t || o.door != door;
}

class _HoodPainter extends CustomPainter {
  final double t;
  final Color body;
  _HoodPainter(this.t, this.body);
  @override
  void paint(Canvas c, Size s) {
    // Engine bay, revealed first.
    final bay = Path()
      ..moveTo(149, 141)
      ..quadraticBezierTo(152, 128, 172, 123)
      ..lineTo(238, 116)
      ..lineTo(432, 113)
      ..lineTo(432, 126)
      ..quadraticBezierTo(395, 131, 372, 141)
      ..lineTo(305, 146)
      ..quadraticBezierTo(225, 135, 149, 141)
      ..close();
    c.save();
    c.clipPath(bay);
    c.drawRect(
      const Rect.fromLTRB(140, 110, 440, 150),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff08090b), Color(0xff23252b)],
        ).createShader(const Rect.fromLTRB(140, 110, 440, 150)),
    );
    void block(List<Offset> p, int a, int b) {
      final path = _poly(p);
      c.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(a), Color(b)],
          ).createShader(path.getBounds()),
      );
      c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0x55a0a6b2),
      );
    }

    block(
      const [
        Offset(232, 121),
        Offset(338, 118),
        Offset(318, 138),
        Offset(206, 135),
      ],
      0xff4b4f58,
      0xff24262c,
    );
    block(
      const [
        Offset(352, 118),
        Offset(402, 117),
        Offset(384, 131),
        Offset(336, 134),
      ],
      0xff33363d,
      0xff16171b,
    );
    // Shade under the panel melts the bay into the bodywork.
    c.drawPath(
      bay,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..color = const Color(0xcc050608)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    c.restore();
    // Panel rotating about the hinge at the windscreen.
    final a = t * 50 * math.pi / 180;
    const hl = Offset(240, 116), hr = Offset(432, 113);
    Offset lift(Offset hinge, Offset v, double reach) =>
        hinge + v * math.cos(a) + Offset(0, -reach * math.sin(a));
    final fl = lift(hl, const Offset(-92, 25), 108);
    final fr = lift(hr, const Offset(-129, 34), 112);
    final bow = Offset.lerp(fl, fr, .5)! + Offset(-6, -9 * math.sin(a) - 3);
    Path panel(double k) {
      Offset p(Offset o) {
        final mid = (hl + hr + fl + fr) / 4;
        return mid + (o - mid) * k;
      }

      final b = p(bow), l = p(fl), r = p(fr);
      return Path()
        ..moveTo(p(hl).dx, p(hl).dy)
        ..lineTo(l.dx, l.dy)
        ..quadraticBezierTo(b.dx, b.dy, r.dx, r.dy)
        ..lineTo(p(hr).dx, p(hr).dy)
        ..close();
    }

    final outer = panel(1), bounds = outer.getBounds();
    c.drawLine(
      const Offset(386, 126),
      Offset.lerp(hr, fr, .55)!,
      Paint()
        ..color = const Color(0xff8c929c)
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    c.drawPath(
      outer,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(body, Colors.white, .25)!,
            Color.lerp(body, Colors.black, .45)!,
          ],
        ).createShader(bounds),
    );
    c.drawPath(
      panel(.93),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff3a3d44), Color(0xff121317)],
        ).createShader(bounds),
    );
    // Insulation pad with pressed, softly lit recesses.
    c.drawPath(
      panel(.80),
      Paint()
        ..color = const Color(0xff1b1d22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    for (final (k0, k1) in [(.14, .46), (.54, .86)]) {
      Offset q(double k, double d) =>
          Offset.lerp(Offset.lerp(fl, fr, k)!, Offset.lerp(hl, hr, k)!, d)!;
      c.drawPath(
        _poly([q(k0, .24), q(k1, .22), q(k1, .78), q(k0, .78)]),
        Paint()
          ..color = const Color(0xff2b2e35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }
    c.drawPath(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Color.lerp(body, Colors.white, .5)!,
    );
  }

  @override
  bool shouldRepaint(_HoodPainter old) => old.t != t || old.body != body;
}

/// Tailgate seen past the rear pillar, drawn behind the body.
class _TrunkPainter extends CustomPainter {
  final double t;
  final Color body;
  _TrunkPainter(this.t, this.body);
  @override
  void paint(Canvas c, Size s) {
    const hinge = Offset(574, 76);
    const length = 78.0;
    // From hanging along the rear to raised above it.
    final angle = (66 - t * 80) * math.pi / 180;
    final dir = Offset(math.cos(angle), math.sin(angle));
    final tip = hinge + dir * length;
    final n = Offset(dir.dy, -dir.dx);
    const far = Offset(-84, -12);
    final under = _poly([hinge, tip, tip + far, hinge + far]);
    c.drawPath(
      under,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xff15161a), Color(0xff3a3d44)],
        ).createShader(under.getBounds()),
    );
    final edge = Path()
      ..moveTo(hinge.dx, hinge.dy)
      ..lineTo((hinge + n * 7).dx, (hinge + n * 7).dy)
      ..quadraticBezierTo(
        (hinge + dir * length * .6 + n * 13).dx,
        (hinge + dir * length * .6 + n * 13).dy,
        tip.dx,
        tip.dy,
      )
      ..lineTo((tip - n * 4).dx, (tip - n * 4).dy)
      ..close();
    c.drawPath(
      edge,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(body, Colors.white, .35)!,
            Color.lerp(body, Colors.black, .35)!,
          ],
        ).createShader(edge.getBounds()),
    );
    c.drawPath(
      _poly([hinge + far, tip + far, tip, hinge]),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = Color.lerp(body, Colors.white, .45)!,
    );
    // Tail lamp at the edge of the gate.
    c.drawLine(
      hinge + dir * length * .74,
      hinge + dir * length * .94,
      Paint()
        ..color = const Color(0xffd32f36)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_TrunkPainter old) => old.t != t || old.body != body;
}

class _Headlights extends StatefulWidget {
  final double steady;
  final bool ground;
  final String? vin;
  const _Headlights(this.steady, {this.ground = false, this.vin});
  @override
  State<_Headlights> createState() => _HeadlightsState();
}

class _HeadlightsState extends State<_Headlights>
    with SingleTickerProviderStateMixin {
  late final flash = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  @override
  void initState() {
    super.initState();
    carFlash.addListener(start);
  }

  DateTime? seen;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    start();
  }

  @override
  void didUpdateWidget(_Headlights old) {
    super.didUpdateWidget(old);
    if (old.vin != widget.vin) {
      flash.stop();
      seen = carFlash.value?.at;
    }
  }

  void start() {
    final event = carFlash.value;
    if (event == null ||
        event.vin != widget.vin ||
        seen == event.at ||
        !mounted) {
      return;
    }
    // Consume on visibility, so returning to home can show the confirmed response.
    if (!TickerMode.valuesOf(context).enabled) return;
    seen = event.at;
    if (DateTime.now().difference(event.at) > const Duration(seconds: 30) ||
        MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    flash.forward(from: 0);
  }

  @override
  void dispose() {
    carFlash.removeListener(start);
    flash.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: flash,
    builder: (_, _) {
      final blink = flash.isAnimating
          ? math.max(0.0, math.sin(flash.value * 6 * math.pi))
          : 0.0;
      final t = flash.isAnimating ? blink : widget.steady;
      return t < .01
          ? const SizedBox()
          : CustomPaint(
              size: Size.infinite,
              painter: _LightPainter(t, ground: widget.ground),
            );
    },
  );
}

class _LightPainter extends CustomPainter {
  final double t;
  final bool ground;
  _LightPainter(this.t, {required this.ground});
  @override
  void paint(Canvas c, Size s) {
    const cold = Color(0xffdcebff);
    if (ground) {
      // Pools of light thrown forwards onto the ground.
      for (final (lamp, pool) in [
        (const Offset(350, 160), const Rect.fromLTRB(80, 282, 380, 346)),
        (const Offset(134, 164), const Rect.fromLTRB(10, 264, 190, 322)),
      ]) {
        final beam = Path()
          ..moveTo(lamp.dx - 18, lamp.dy)
          ..lineTo(lamp.dx + 18, lamp.dy)
          ..lineTo(pool.right - 30, pool.center.dy)
          ..lineTo(pool.left + 30, pool.center.dy)
          ..close();
        c.drawPath(
          beam,
          Paint()
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14)
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                cold.withValues(alpha: .34 * t),
                cold.withValues(alpha: .03 * t),
              ],
            ).createShader(beam.getBounds()),
        );
        c.save();
        c.translate(pool.center.dx, pool.center.dy);
        c.scale(pool.width / 2, pool.height / 2);
        c.drawCircle(
          Offset.zero,
          1,
          Paint()
            ..shader = RadialGradient(
              colors: [
                cold.withValues(alpha: .34 * t),
                cold.withValues(alpha: 0),
              ],
            ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1)),
        );
        c.restore();
      }
      return;
    }
    for (final (p, r) in [
      (const Offset(352, 158), 46.0),
      (const Offset(135, 163), 26.0),
    ]) {
      final rect = Rect.fromCircle(center: p, radius: r);
      c.drawOval(
        rect,
        Paint()
          ..shader = RadialGradient(
            colors: [
              cold.withValues(alpha: .5 * t),
              cold.withValues(alpha: 0),
            ],
          ).createShader(rect),
      );
    }
    void strip(Offset a, Offset b, double w) {
      c.drawLine(
        a,
        b,
        Paint()
          ..color = cold.withValues(alpha: .9 * t)
          ..strokeWidth = w * 2.6
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5),
      );
      c.drawLine(
        a,
        b,
        Paint()
          ..color = Colors.white.withValues(alpha: t)
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round,
      );
    }

    strip(const Offset(316, 152.5), const Offset(384, 148), 2.2);
    strip(const Offset(316, 167), const Offset(379, 164), 2.4);
    strip(const Offset(129, 167), const Offset(141, 168.5), 2.2);
    for (final p in const [
      Offset(343, 159),
      Offset(373, 157),
      Offset(137, 157),
    ]) {
      c.drawCircle(
        p,
        7,
        Paint()
          ..color = cold.withValues(alpha: .95 * t)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      c.drawCircle(p, 3.2, Paint()..color = Colors.white.withValues(alpha: t));
    }
  }

  @override
  bool shouldRepaint(_LightPainter old) => old.t != t || old.ground != ground;
}

/// Lit floor so the contact shadow reads on dark backgrounds too.
class FloorPainter extends CustomPainter {
  final bool dark;
  const FloorPainter({required this.dark});
  @override
  void paint(Canvas c, Size s) {
    void pool(double w, double h, Color color) {
      c.save();
      c.translate(s.width / 2, s.height / 2);
      c.scale(s.width * w / 2, s.height * h / 2);
      c.drawCircle(
        Offset.zero,
        1,
        Paint()
          ..shader = RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1)),
      );
      c.restore();
    }

    if (dark) {
      pool(.86, .9, const Color(0xc03c404d));
      pool(.62, .55, const Color(0x30a9b4d0));
    } else {
      pool(.86, .9, Colors.white);
    }
  }

  @override
  bool shouldRepaint(FloorPainter old) => old.dark != dark;
}
