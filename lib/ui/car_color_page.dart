import 'package:material_ui/material_ui.dart';
import '../models/app_state.dart';
import 'car_view.dart';
import 'components.dart';
import 'design.dart';

/// What the settings row shows.
String carColorName(AppState state) {
  final view = state.carAppearance;
  if (!view.containsKey('paint')) return '跟随车辆';
  for (final e in carPaints.entries) {
    if (e.value.toARGB32() == view['paint']) return e.key;
  }
  return '照片原色';
}

/// Paint of the car picture. Nothing is sent to the vehicle.
class CarColorPage extends StatefulWidget {
  final AppState state;
  const CarColorPage({super.key, required this.state});
  @override
  State<CarColorPage> createState() => _CarColorState();
}

class _CarColorState extends State<CarColorPage> {
  // Bound to the car this page was opened for.
  late final String vin;
  late final String? scope;
  late final int generation;
  bool saving = false;
  AppState get state => widget.state;
  bool get valid =>
      state.loggedIn &&
      state.vin == vin &&
      state.garage.accountKey == scope &&
      state.authGeneration == generation;

  Future<void> choose(Map<String, dynamic> view) async {
    if (saving || !valid) return;
    setState(() => saving = true);
    try {
      await state.setCarAppearance(view);
    } catch (_) {
      if (mounted && valid) toast(context, '颜色未保存，请重试', success: false);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  void initState() {
    super.initState();
    vin = state.vin;
    scope = state.garage.accountKey;
    generation = state.authGeneration;
  }

  @override
  Widget build(BuildContext context) => StateView(
    state: state,
    builder: (context) {
      if (!valid) {
        return const AppPage(
          title: '爱车颜色',
          child: EmptyView('车辆已切换', '请返回重新选择'),
        );
      }
      final view = state.carAppearance;
      final follows = !view.containsKey('paint');
      final name = state.colorName;
      final dark = Theme.of(context).brightness == Brightness.dark;
      return AppPage(
        title: '爱车颜色',
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          children: [
            SizedBox(
              height: 230,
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
                  CarView(CarLook.of(state)),
                ],
              ),
            ),
            SoftCard(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: SwitchListTile(
                title: const Text('跟随车辆颜色'),
                subtitle: Text(
                  name.isEmpty
                      ? '车辆暂未上报颜色'
                      : paintFor(name) == null
                      ? '$name（暂无对应车漆）'
                      : '官方车色：$name',
                ),
                value: follows,
                onChanged: saving
                    ? null
                    : (v) => choose(
                        v ? {} : {'paint': CarLook.of(state).paint?.toARGB32()},
                      ),
              ),
            ),
            const SectionTitle('选择车漆'),
            LayoutBuilder(
              builder: (context, box) => Wrap(
                runSpacing: 16,
                children: [
                  for (final (label, color) in [
                    for (final e in carPaints.entries) (e.key, e.value),
                    ('照片原色', null),
                  ])
                    SizedBox(
                      width: (box.maxWidth / 4).floorToDouble(),
                      child: _swatch(
                        context,
                        label,
                        color,
                        !follows && view['paint'] == color?.toARGB32(),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Text(
              '颜色会用在爱车页等所有车辆图片上，为屏幕近似效果，不影响真实车辆。',
              style: type(13, color: mutedOf(context)).copyWith(height: 1.5),
            ),
          ],
        ),
      );
    },
  );

  Widget _swatch(
    BuildContext context,
    String label,
    Color? color,
    bool selected,
  ) {
    final colors = Theme.of(context).colorScheme;
    final base = color ?? const Color(0xff6f7276);
    void tap() => choose({'paint': color?.toARGB32()});
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: saving ? null : tap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: saving ? null : tap,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 58,
              height: 58,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  width: 2,
                  color: colors.onSurface.withValues(alpha: selected ? 1 : 0),
                ),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.outlineVariant),
                  gradient: RadialGradient(
                    center: const Alignment(-.4, -.5),
                    radius: 1.1,
                    colors: [
                      Color.lerp(base, Colors.white, .55)!,
                      base,
                      Color.lerp(base, Colors.black, .35)!,
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 7),
            Text(
              label,
              textAlign: TextAlign.center,
              style: type(12, color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
