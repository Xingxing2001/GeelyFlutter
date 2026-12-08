import 'package:material_ui/material_ui.dart';
import '../models/app_state.dart';
import 'car_view.dart';
import 'components.dart';
import 'design.dart';

/// Look at the car. Sends nothing to the vehicle.
class CarStudioPage extends StatefulWidget {
  final AppState state;
  const CarStudioPage({super.key, required this.state});
  @override
  State<CarStudioPage> createState() => _CarStudioState();
}

class _CarStudioState extends State<CarStudioPage> {
  late final String carVin = widget.state.vin;
  late final String? scope = widget.state.garage.accountKey;
  late final int generation = widget.state.authGeneration;
  bool saving = false;
  late String lastReport;
  @override
  void initState() {
    super.initState();
    lastReport = widget.state.carReportKey;
    widget.state.addListener(syncReport);
  }

  @override
  void dispose() {
    widget.state.removeListener(syncReport);
    super.dispose();
  }

  void syncReport() {
    if (!valid || saving || lastReport == widget.state.carReportKey) return;
    final actual = CarLook.actual(widget.state);
    setState(() {
      lastReport = widget.state.carReportKey;
      lights = actual.lights;
      hood = actual.hood;
      trunk = actual.trunk;
      windows = actual.frontWindow > 0 || actual.rearWindow > 0;
    });
  }

  Future<void> reset() async {
    if (!valid || saving) return;
    setState(() => saving = true);
    try {
      await widget.state.setCarAppearance({});
      if (valid) {
        final actual = real;
        setState(() {
          paint = actual.paint;
          lights = actual.lights;
          hood = actual.hood;
          trunk = actual.trunk;
          windows = actual.frontWindow > 0 || actual.rearWindow > 0;
          lastReport = widget.state.carReportKey;
        });
      }
    } catch (_) {
      if (mounted && valid) toast(context, '外观未保存，请重试', success: false);
    } finally {
      if (mounted) {
        setState(() => saving = false);
        syncReport();
      }
    }
  }

  bool get valid =>
      mounted &&
      widget.state.loggedIn &&
      widget.state.vin == carVin &&
      widget.state.garage.accountKey == scope &&
      widget.state.authGeneration == generation;
  CarLook get real => CarLook.actual(widget.state);
  late final CarLook initial = CarLook.of(widget.state);
  late Color? paint = initial.paint;
  late bool lights = initial.lights, hood = initial.hood, trunk = initial.trunk;
  late bool windows = initial.frontWindow > 0 || initial.rearWindow > 0;

  @override
  Widget build(BuildContext context) => StateView(
    state: widget.state,
    builder: (context) => valid
        ? _page(context)
        : const AppPage(title: '外观展示', child: EmptyView('车辆已切换', '请返回查看当前爱车')),
  );
  Future<void> apply(VoidCallback change) async {
    if (saving || !valid) return;
    syncReport();
    final before = CarLook.of(widget.state);
    setState(() {
      change();
      saving = true;
    });
    try {
      await widget.state.setCarAppearance({
        'paint': paint?.toARGB32(),
        'lights': lights,
        'hood': hood,
        'trunk': trunk,
        'frontWindow': windows ? 1.0 : 0.0,
        'rearWindow': windows ? 1.0 : 0.0,
        'reportAt': widget.state.carReportKey,
      });
    } catch (_) {
      if (mounted && valid) {
        setState(() {
          paint = before.paint;
          lights = before.lights;
          hood = before.hood;
          trunk = before.trunk;
          windows = before.frontWindow > 0 || before.rearWindow > 0;
        });
        toast(context, '外观未保存，请重试', success: false);
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
        syncReport();
      }
    }
  }

  Widget _page(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final name = '${widget.state.selected?['colorName'] ?? ''}'.trim();
    return AppPage(
      title: '外观展示',
      child: ListView(
        clipBehavior: Clip.none,
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          SizedBox(
            height: 240,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Positioned(
                  left: -20,
                  right: -20,
                  bottom: 0,
                  height: 110,
                  child: CustomPaint(painter: FloorPainter(dark: dark)),
                ),
                OverflowBox(
                  maxWidth: MediaQuery.sizeOf(context).width * 1.18,
                  child: CarView(
                    CarLook(
                      paint: paint,
                      lights: lights,
                      hood: hood,
                      trunk: trunk,
                      frontWindow: windows ? 1 : 0,
                      rearWindow: windows ? 1 : 0,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Row(
            children: [
              _toggle(
                '车灯',
                Icons.highlight_outlined,
                lights,
                () => lights = !lights,
              ),
              _toggle(
                '车窗',
                Icons.window_outlined,
                windows,
                () => windows = !windows,
              ),
              _toggle(
                '引擎盖',
                Icons.car_repair_outlined,
                hood,
                () => hood = !hood,
              ),
              _toggle(
                '后备厢',
                Icons.luggage_outlined,
                trunk,
                () => trunk = !trunk,
              ),
            ],
          ),
          const SizedBox(height: 26),
          Text('车身颜色', style: type(16, weight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(
            paint != real.paint
                ? '正在预览其他颜色'
                : name.isEmpty
                ? '未读取到车身颜色，默认显示原图颜色'
                : real.paint == null
                ? '你的车：$name（暂无对应车漆，显示原图颜色）'
                : '你的车：$name，首页已自动匹配',
            style: type(13, color: mutedOf(context)),
          ),
          const SizedBox(height: 14),
          Wrap(
            runSpacing: 14,
            children: [
              _swatch('原图', null),
              for (final e in carPaints.entries) _swatch(e.key, e.value),
            ],
          ),
          const SizedBox(height: 24),
          const InfoBanner('外观效果同步爱车页，不会下发车辆控制指令。颜色为屏幕近似效果。'),
          const SizedBox(height: 12),
          TextButton(
            onPressed: saving ? null : reset,
            child: const Text('跟随车辆状态'),
          ),
        ],
      ),
    );
  }

  Widget _toggle(String label, IconData icon, bool on, VoidCallback f) {
    final colors = Theme.of(context).colorScheme;
    void tap() {
      apply(f);
    }

    return Expanded(
      child: Semantics(
        button: true,
        toggled: on,
        label: label,
        excludeSemantics: true,
        onTap: saving ? null : tap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: saving ? null : tap,
          child: Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: on ? AppColors.primary : colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Icon(icon, color: on ? Colors.white : colors.onSurface),
              ),
              const SizedBox(height: 8),
              Text(label, style: type(13, color: colors.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _swatch(String label, Color? color) {
    final colors = Theme.of(context).colorScheme;
    final selected = paint == color;
    void tap() {
      apply(() => paint = color);
    }

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: saving ? null : tap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: saving ? null : tap,
        child: SizedBox(
          width: ((MediaQuery.sizeOf(context).width - 40) / 6).floorToDouble(),
          child: Column(
            children: [
              Container(
                width: 46,
                height: 46,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    width: 2,
                    color: selected ? colors.primary : Colors.transparent,
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.outlineVariant),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color.lerp(
                          color ?? const Color(0xff8a8d92),
                          Colors.white,
                          .35,
                        )!,
                        color ?? const Color(0xff55585c),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                label,
                textAlign: TextAlign.center,
                style: type(11, color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
