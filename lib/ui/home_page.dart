import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../models/app_state.dart';
import 'design.dart';
import 'components.dart';
import 'app_background.dart';
import 'car_view.dart';
import 'home_tiles.dart';
import 'home_context_cards.dart';
import 'vehicle_pages.dart';
import 'lock_slider.dart';
import 'control_pages.dart';
import '../models/control_command.dart';

class HomePage extends StatelessWidget {
  final AppState state;
  final VoidCallback? onProfile;
  const HomePage({super.key, required this.state, this.onProfile});
  void choose(BuildContext context) => showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => StateView(
      state: state,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheet).height * .65,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SheetHeader(
                '切换车辆',
                trailing: IconButton(
                  tooltip: '刷新车辆',
                  onPressed: state.busy ? null : () => state.reload(),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ),
              Flexible(
                child: StateView(
                  state: state,
                  builder: (c) => state.cars.isEmpty
                      ? const EmptyView('暂无车辆', '刷新后重试')
                      : ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
                          itemCount: state.cars.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (c, i) {
                            final car = state.cars[i];
                            final active = car['vin'] == state.vin;
                            return SoftCard(
                              padding: EdgeInsets.zero,
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                leading: SizedBox(
                                  width: 84,
                                  height: 48,
                                  child: CarView(
                                    active
                                        ? CarLook.of(state)
                                        : CarLook(
                                            paint: CarLook.paintForVehicle(
                                              state,
                                              car,
                                            ),
                                          ),
                                  ),
                                ),
                                title: Text(
                                  '${car['seriesName'] ?? car['modelName'] ?? '我的车辆'}',
                                  style: type(16, weight: FontWeight.w500),
                                ),
                                subtitle: Text(
                                  state.garage.preference('maskPlate')
                                      ? '车牌已隐藏'
                                      : '${car['plateNo'] ?? '—'}',
                                  style: type(13, color: mutedOf(context)),
                                ),
                                trailing: active
                                    ? Icon(
                                        Icons.check_circle_rounded,
                                        semanticLabel: '当前车辆',
                                        color: Theme.of(c).colorScheme.primary,
                                      )
                                    : const Icon(Icons.chevron_right_rounded),
                                onTap: state.busy || state.controlBusy
                                    ? null
                                    : () async {
                                        Navigator.pop(sheet);
                                        if (!active) {
                                          await state.selectCar(car);
                                        }
                                      },
                              ),
                            );
                          },
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => AppBackground(
    store: state.appearance,
    style: BackdropStyle.soft,
    child: SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (c, box) {
          final bottom = MediaQuery.paddingOf(c).bottom;
          final usable = box.maxHeight - bottom - 16;
          final compact = usable < 670;
          final widthScale = (box.maxWidth / 410).clamp(.7, 1.22);
          final fuel = double.tryParse(
            state.value('runningStatus', 'fuelLevelPct'),
          );
          return Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 18 : 20,
              8,
              compact ? 18 : 20,
              bottom + 8,
            ),
            child: Column(
              children: [
                _header(c, widthScale),
                if (state.error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline, size: 15, color: mutedOf(c)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            state.error!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: type(11, color: mutedOf(c)),
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (c, viewport) {
                      final textScale = MediaQuery.textScalerOf(c).scale(1);
                      final metricsHeight =
                          (compact ? 65.0 : 78.0) + (textScale - 1) * 28;
                      final controlsHeight =
                          (compact ? 150.0 : 170.0) + (textScale - 1) * 36;
                      final heroHeight = math.max(
                        120.0,
                        viewport.maxHeight -
                            metricsHeight -
                            controlsHeight -
                            16,
                      );
                      final scale = math
                          .min(
                            widthScale,
                            heroHeight /
                                (state.garage.preference('hideCar')
                                    ? 250
                                    : 340),
                          )
                          .clamp(.1, 1.22);
                      return CustomScrollView(
                        key: ValueKey('home-scroll-${state.vin}'),
                        scrollCacheExtent: const ScrollCacheExtent.pixels(0),
                        physics: const ClampingScrollPhysics(),
                        slivers: [
                          SliverToBoxAdapter(
                            child: SizedBox(
                              height: heroHeight,
                              child: Center(child: _hero(c, scale, fuel)),
                            ),
                          ),
                          SliverPersistentHeader(
                            pinned: true,
                            delegate: _HomeMetricsHeader(
                              height: metricsHeight,
                              child: HomeTiles(
                                state: state,
                                compact: compact,
                                section: HomeTileSection.metrics,
                              ),
                            ),
                          ),
                          SliverToBoxAdapter(
                            child: SizedBox(
                              height: controlsHeight,
                              child: Center(
                                child: HomeTiles(
                                  state: state,
                                  compact: compact,
                                  section: HomeTileSection.controls,
                                ),
                              ),
                            ),
                          ),
                          SliverLayoutBuilder(
                            builder: (context, constraints) => SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (_, index) => Padding(
                                  padding: const EdgeInsets.only(bottom: 18),
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minHeight: math.max(
                                        260,
                                        viewport.maxHeight - metricsHeight,
                                      ),
                                    ),
                                    child: Align(
                                      alignment: Alignment.topCenter,
                                      child: HomeContextCards(
                                        key: ValueKey(
                                          'context-${state.authGeneration}-${state.vin}',
                                        ),
                                        state: state,
                                        loadMap:
                                            constraints.remainingPaintExtent >
                                            100,
                                      ),
                                    ),
                                  ),
                                ),
                                childCount: 1,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                LockSlider(
                  key: ValueKey('lock-${state.vin}'),
                  locked: state.locked,
                  enabled: !state.remoteBlocked,
                  disabledReason: state.isDriving
                      ? '行驶中暂不可用'
                      : state.controlBusy
                      ? '操作处理中'
                      : '暂不可用',
                  onLock: (lock) =>
                      runControl(c, state, ControlCommand.lock(lock)),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
  Widget _header(BuildContext context, double scale) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Tooltip(
              message: '切换车辆',
              child: Semantics(
                button: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => choose(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 8,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                '${state.selected?['seriesName'] ?? '我的爱车'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type(
                                  20 * scale,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.arrow_drop_down_rounded,
                              size: 30,
                              color: colors.onSurface,
                            ),
                          ],
                        ),
                        Text(
                          state.plate,
                          style: type(13, color: colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: '刷新车辆状态',
          onPressed: state.busy ? null : () => state.reload(renew: true),
          icon: state.busy
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh_rounded),
        ),
        IconButton(
          tooltip: '个人中心',
          onPressed: onProfile,
          icon: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.surfaceContainerHigh,
            ),
            child: Center(
              child: state.avatarUrl == null
                  ? LineIcon('user', size: 22, color: colors.onSurface)
                  : ClipOval(
                      child: Image.network(
                        state.avatarUrl!,
                        width: 40,
                        height: 40,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => LineIcon('user', size: 22),
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _hero(BuildContext context, double scale, double? fuel) {
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final reading = state.value('runningStatus', 'fuelLevelPct');
    return SizedBox(
      height: (state.garage.preference('hideCar') ? 250 : 340) * scale,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Fade the floor to transparent before the scroll viewport clips it.
          if (!state.garage.preference('hideCar'))
            Positioned(
              left: 0,
              right: 0,
              top: 238 * scale,
              bottom: 0,
              child: CustomPaint(painter: FloorPainter(dark: dark)),
            ),
          Positioned(
            top: 6 * scale,
            left: 0,
            right: 0,
            child: Center(
              child: SizedBox.square(
                dimension: 238 * scale,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: fuel ?? 0),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 1100),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, child) => CustomPaint(
                    painter: FuelArcPainter(
                      fuel == null ? null : v,
                      level: fuel,
                      dark: dark,
                    ),
                    child: child,
                  ),
                  child: Align(
                    alignment: const Alignment(0, -.2),
                    child: SizedBox(
                      width: 150 * scale,
                      height: 110 * scale,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Semantics(
                              label: '油量 $reading%',
                              excludeSemantics: true,
                              child: Text.rich(
                                TextSpan(
                                  text: reading,
                                  style: type(
                                    54 * scale,
                                    weight: FontWeight.w700,
                                  ).copyWith(height: 1.05),
                                  children: [
                                    TextSpan(
                                      text: '%',
                                      style: type(
                                        20 * scale,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                LineIcon('fuel', size: 16 * scale),
                                const SizedBox(width: 5),
                                Text(
                                  '剩余油量',
                                  style: type(
                                    14,
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: fuelColors(
                                  fuel,
                                )[0].withValues(alpha: .18),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                fuelStatus(fuel),
                                style: type(12, weight: FontWeight.w500),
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
          ),
          if (!state.garage.preference('hideCar'))
            Positioned(
              top: 168 * scale,
              left: 0,
              right: 0,
              height: 160 * scale,
              child: Semantics(
                button: true,
                label: '查看车辆健康',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => pushPage(context, HealthPage(state: state)),
                  child: CarView(CarLook.of(state), flashVin: state.vin),
                ),
              ),
            ),
          if (!state.garage.preference('hideCar'))
            Positioned(
              right: MediaQuery.sizeOf(context).width * .22,
              top: 240 * scale,
              child: Semantics(
                label: state.locked == null
                    ? '车锁状态待同步'
                    : state.locked!
                    ? '车门已锁定'
                    : '车门已解锁',
                child: Glass(
                  radius: 12,
                  padding: const EdgeInsets.all(5),
                  child: state.locked == null
                      ? Icon(
                          Icons.help_outline_rounded,
                          size: 11,
                          color: mutedOf(context),
                        )
                      : LineIcon(
                          state.locked! ? 'lock' : 'unlock',
                          size: 11,
                          color: state.locked!
                              ? colors.primary
                              : (dark
                                    ? const Color(0xffd7bc88)
                                    : const Color(0xff886c3f)),
                        ),
                ),
              ),
            ),
          if (state.isDriving)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.speed_rounded,
                        size: 15,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 5),
                      Text('行驶中', style: type(11, color: colors.primary)),
                    ],
                  ),
                ),
              ),
            ),
          if (!state.isDriving && openParts(state).isNotEmpty)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Center(
                child: Semantics(
                  button: true,
                  child: GestureDetector(
                    onTap: () => pushPage(context, WindowsPage(state: state)),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Color.alphaBlend(
                          const Color(0xffffb35c).withValues(alpha: .22),
                          colors.surfaceContainerLow,
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        '${openParts(state).join('、')}未关闭',
                        style: type(12, weight: FontWeight.w500),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

List<Color> fuelColors(double? level) => level == null
    ? const [Color(0xff888b96), Color(0xffb2b6c0)]
    : level < 20
    ? const [Color(0xfffa4949), Color(0xffff8f68)]
    : level < 35
    ? const [Color(0xffd99b35), Color(0xffffca72)]
    : const [Color(0xff10a485), Color(0xff67dfac)];
String fuelStatus(double? level) => level == null
    ? '等待同步'
    : level < 20
    ? '请尽快加油'
    : level < 35
    ? '留意续航'
    : '油量充足';

class FuelArcPainter extends CustomPainter {
  final double? percent, level;
  final bool dark;
  FuelArcPainter(this.percent, {this.level, this.dark = false});
  static const start = math.pi * 5 / 6, sweep = math.pi * 4 / 3;
  @override
  void paint(Canvas c, Size s) {
    final center = s.center(Offset.zero), u = s.width / 238;
    final disc = Rect.fromCircle(center: center, radius: s.width / 2);
    final colors = fuelColors(level);
    Offset at(double angle, double r) =>
        center + Offset(math.cos(angle), math.sin(angle)) * r * u;
    Paint stroke(double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * u;
    c.drawOval(
      disc,
      Paint()
        ..shader = RadialGradient(
          colors: dark
              ? const [Color(0xff1c1e26), Color(0xff101116), Color(0xff0a0b0e)]
              : const [Colors.white, Color(0xffedf0f5), Color(0xffdfe4ec)],
          stops: const [0, .72, 1],
        ).createShader(disc),
    );
    c.drawOval(
      disc.deflate(.6 * u),
      stroke(1.2)
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [Color(0xff5d6273), Color(0x005d6273)]
              : const [Colors.white, Color(0x00ffffff)],
        ).createShader(disc),
    );
    final rest = dark ? const Color(0xff2b2e38) : const Color(0xffc5ccd8);
    final value = percent?.clamp(0, 100).toDouble();
    final active = value == null ? 0.0 : sweep * value / 100;
    // Scale outside the arc.
    for (var i = 0; i <= 40; i++) {
      final major = i % 10 == 0;
      final lit = value != null && value > 0 && i * 2.5 <= value;
      final a = start + sweep * i / 40;
      c.drawLine(
        at(a, 110),
        at(a, major ? 116 : 113),
        Paint()
          ..strokeWidth = (major ? 2 : 1.1) * u
          ..strokeCap = StrokeCap.round
          ..color = lit ? Color.lerp(colors[0], colors[1], i / 40)! : rest,
      );
    }
    final arc = Rect.fromCircle(center: center, radius: 100 * u);
    final inner = Rect.fromCircle(center: center, radius: 86 * u);
    c.drawArc(
      arc,
      start,
      sweep,
      false,
      stroke(8)
        ..color = rest
        ..strokeCap = StrokeCap.round,
    );
    for (final (text, a) in [('E', start), ('F', start + sweep)]) {
      final p = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: 'sans-serif',
            fontSize: 12 * u,
            fontWeight: FontWeight.w600,
            color: dark ? const Color(0xffa0a3af) : const Color(0xff6d727e),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      p.paint(c, at(a, 70) - Offset(p.width / 2, p.height / 2));
      p.dispose();
    }
    if (active <= 0) {
      return;
    }
    Shader shade(Rect r, List<Color> list) => SweepGradient(
      endAngle: sweep,
      colors: list,
      transform: const GradientRotation(start),
    ).createShader(r);
    // Halo, inner glow, then the crisp arc.
    c.drawArc(
      arc,
      start,
      active,
      false,
      stroke(14)
        ..shader = shade(arc, [for (final x in colors) x.withValues(alpha: .5)])
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 8 * u),
    );
    // Segmented inner band.
    final segments = (active / sweep * 48).floor();
    for (var i = 0; i < segments; i++) {
      c.drawArc(
        inner,
        start + sweep * i / 48,
        sweep / 48 * .62,
        false,
        stroke(9)
          ..color = Color.lerp(
            colors[0],
            colors[1],
            i / 48,
          )!.withValues(alpha: .12 + .33 * i / 48),
      );
    }
    c.drawArc(
      arc,
      start,
      active,
      false,
      stroke(8)
        ..strokeCap = StrokeCap.butt
        ..shader = shade(arc, colors),
    );
    final tip = at(start + active, 100);
    c.drawCircle(
      tip,
      11 * u,
      Paint()
        ..color = colors[1].withValues(alpha: .8)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 * u),
    );
    c.drawCircle(tip, 7 * u, Paint()..color = Colors.white);
    c.drawCircle(tip, 3.4 * u, Paint()..color = colors[1]);
  }

  @override
  bool shouldRepaint(FuelArcPainter old) =>
      old.percent != percent || old.level != level || old.dark != dark;
}

class _HomeMetricsHeader extends SliverPersistentHeaderDelegate {
  final double height;
  final Widget child;
  const _HomeMetricsHeader({required this.height, required this.child});
  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;
  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => ClipRect(
    child: Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      alignment: Alignment.center,
      child: child,
    ),
  );
  @override
  bool shouldRebuild(_HomeMetricsHeader old) =>
      height != old.height || child != old.child;
}
