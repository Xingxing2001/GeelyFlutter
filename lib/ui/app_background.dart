import 'package:material_ui/material_ui.dart';
import '../models/appearance_store.dart';

class AppearanceScope extends InheritedNotifier<AppearanceStore> {
  const AppearanceScope({
    super.key,
    required AppearanceStore store,
    required super.child,
  }) : super(notifier: store);
  static AppearanceStore? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppearanceScope>()?.notifier;
}

enum BackdropStyle { hero, soft, login }

/// Charcoal canvas with a subtle studio light. No imagery.
class AppBackground extends StatelessWidget {
  final AppearanceStore? store;
  final BackdropStyle style;
  final Widget? child;
  const AppBackground({
    super.key,
    this.store,
    this.style = BackdropStyle.hero,
    this.child,
  });
  @override
  Widget build(BuildContext context) {
    final bg = Theme.of(context).scaffoldBackgroundColor;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final lift = dark ? const Color(0xff1d1f27) : Colors.white;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        gradient: switch (style) {
          BackdropStyle.hero => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [bg, lift, bg, bg],
            stops: const [0, .4, .56, 1],
          ),
          BackdropStyle.login => RadialGradient(
            center: const Alignment(.9, -.9),
            radius: 1.1,
            colors: [
              Color.alphaBlend(
                const Color(0xff006ce8).withValues(alpha: dark ? .30 : .14),
                bg,
              ),
              bg,
            ],
          ),
          BackdropStyle.soft => null,
        },
      ),
      child: child,
    );
  }
}
