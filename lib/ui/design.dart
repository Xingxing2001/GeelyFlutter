import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

/// Technical Latin letters and figures; Chinese comes from the system font.
const appFont = 'Barlow';

abstract final class AppColors {
  static const primary = Color(0xff006ce8);
  static const danger = Color(0xffd03642);
  static const paleBlue = Color(0xffe8f1ff);
  static const ink = Color(0xff20232b);
  static const muted = Color(0xff888b96);
  static const body = Color(0xff666b77);
  static const fuelText = Color(0xff062d24);
  static const mint = Color(0xff62e2cb);
  static const champagne = Color(0xff958a70);
  static const canvas = Color(0xfff5f6f8);
}

/// Secondary text colour. Always resolved from the active theme.
Color mutedOf(BuildContext context) =>
    Theme.of(context).colorScheme.onSurfaceVariant;

/// Text without an explicit colour inherits the theme's primary ink.
TextStyle type(
  double size, {
  Color? color,
  FontWeight weight = FontWeight.w400,
}) => TextStyle(
  fontSize: size > 12 ? size * .92 : size,
  color: color,
  fontWeight: weight == FontWeight.w700 ? FontWeight.w600 : weight,
  height: 1.2,
  // Large figures are set tighter; digits keep their width as they change.
  letterSpacing: size >= 34
      ? -1
      : size >= 20
      ? -.3
      : null,
  fontFeatures: const [FontFeature.tabularFigures()],
);

/// The one card material: a top-lit plane with a hairline edge.
BoxDecoration premiumSurface(
  BuildContext context, {
  double radius = 22,
  Color? accent,
}) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final base = Theme.of(context).colorScheme.surfaceContainerLow;
  final lit = accent == null
      ? base
      : Color.alphaBlend(accent.withValues(alpha: dark ? .16 : .14), base);
  return BoxDecoration(
    borderRadius: BorderRadius.circular(radius),
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color.alphaBlend(Colors.white.withValues(alpha: dark ? .035 : 1), lit),
        lit,
      ],
    ).withAccent(accent != null && !dark ? lit : null),
    border: Border.all(
      color:
          accent?.withValues(alpha: .75) ??
          (dark
              ? Colors.white.withValues(alpha: .065)
              : Colors.black.withValues(alpha: .045)),
    ),
    boxShadow: dark
        ? null
        : [
            BoxShadow(
              color: const Color(0xff1b2433).withValues(alpha: .05),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
  );
}

extension on LinearGradient {
  LinearGradient withAccent(Color? flat) => flat == null
      ? this
      : LinearGradient(begin: begin, end: end, colors: [flat, flat]);
}

/// Cards settle slightly under the finger.
class PressScale extends StatefulWidget {
  final Widget child;
  final bool enabled;
  const PressScale({super.key, required this.child, this.enabled = true});
  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool down = false;
  void set(bool v) {
    if (mounted && down != v) setState(() => down = v);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: widget.enabled ? (_) => set(true) : null,
    onPointerUp: (_) => set(false),
    onPointerCancel: (_) => set(false),
    child: AnimatedScale(
      scale: down && !MediaQuery.disableAnimationsOf(context) ? .965 : 1,
      duration: const Duration(milliseconds: 130),
      curve: Curves.easeOut,
      child: widget.child,
    ),
  );
}

/// The app's mark.
class BrandLogo extends StatelessWidget {
  final double width;
  const BrandLogo({super.key, required this.width});
  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      'assets/images/logo.png',
      width: width,
      semanticLabel: 'Geely Relay',
      filterQuality: FilterQuality.high,
    );
    if (Theme.of(context).brightness == Brightness.dark) return image;
    // Deep silver on light surfaces retains the mark's blue circuit detail.
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix([
        .52,
        0,
        0,
        0,
        0,
        0,
        .58,
        0,
        0,
        0,
        0,
        0,
        .68,
        0,
        0,
        0,
        0,
        0,
        1,
        0,
      ]),
      child: image,
    );
  }
}

class LineIcon extends StatelessWidget {
  final String name;
  final double size;
  final Color? color;
  final bool filled;
  const LineIcon(
    this.name, {
    super.key,
    this.size = 28,
    this.color,
    this.filled = false,
  });
  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(
      foregroundPainter: _LinePainter(
        name,
        color ?? Theme.of(context).colorScheme.onSurfaceVariant,
        filled: filled,
      ),
    ),
  );
}

class _LinePainter extends CustomPainter {
  final String name;
  final Color color;
  final bool filled;
  _LinePainter(this.name, this.color, {this.filled = false});
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 32, size.height / 32);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.85
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void line(double x, double y, double a, double b) =>
        canvas.drawLine(Offset(x, y), Offset(a, b), p);
    final tint = Paint()..color = color.withValues(alpha: filled ? .28 : 0);
    switch (name) {
      case 'climate':
        canvas.drawCircle(const Offset(16, 16), 2.5, p);
        for (var i = 0; i < 4; i++) {
          canvas.save();
          canvas.translate(16, 16);
          canvas.rotate(i * math.pi / 2);
          canvas.drawPath(
            Path()
              ..moveTo(1, -4)
              ..cubicTo(-1, -7, -2, -11, 2, -11)
              ..cubicTo(7, -11, 10, -6, 5, -3),
            p,
          );
          canvas.restore();
        }
      case 'find':
        canvas.drawPath(
          Path()
            ..moveTo(5, 13)
            ..lineTo(10, 13)
            ..lineTo(17, 8)
            ..lineTo(17, 24)
            ..lineTo(10, 19)
            ..lineTo(5, 19)
            ..close(),
          p,
        );
        line(9, 20, 10, 25);
        canvas.drawArc(
          const Rect.fromLTWH(15, 10, 12, 12),
          -.75,
          1.5,
          false,
          p,
        );
        canvas.drawArc(const Rect.fromLTWH(12, 5, 24, 22), -.65, 1.3, false, p);
      case 'heat':
        canvas.drawPath(
          Path()
            ..moveTo(13, 19)
            ..lineTo(13, 7)
            ..cubicTo(13, 2, 19, 2, 19, 7)
            ..lineTo(19, 19)
            ..cubicTo(26, 25, 20, 30, 16, 29)
            ..cubicTo(10, 29, 7, 23, 13, 19),
          p,
        );
        line(16, 10, 16, 23);
        canvas.drawCircle(const Offset(16, 24), 2, p);
        line(22, 8, 25, 8);
        line(22, 13, 25, 13);
      case 'light':
        canvas.drawPath(
          Path()
            ..moveTo(18, 7)
            ..cubicTo(5, 6, 3, 12, 3, 16)
            ..cubicTo(3, 23, 10, 25, 18, 25)
            ..close(),
          p,
        );
        for (var i = 0; i < 4; i++) {
          line(23, 8 + i * 5, 29, 8 + i * 5);
        }
      case 'window':
        canvas.drawPath(
          Path()
            ..moveTo(5, 26)
            ..lineTo(5, 14)
            ..lineTo(13, 6)
            ..lineTo(25, 6)
            ..lineTo(27, 14)
            ..lineTo(27, 26)
            ..close(),
          p,
        );
        line(6, 15, 26, 15);
        line(19, 20, 24, 20);
      case 'wheel':
        canvas.drawCircle(const Offset(16, 16), 11.5, p);
        canvas.drawCircle(const Offset(16, 17), 3.2, p);
        if (filled) canvas.drawCircle(const Offset(16, 17), 3.2, tint);
        line(5, 14.5, 12.8, 16.4);
        line(27, 14.5, 19.2, 16.4);
        line(16, 20.2, 16, 27.4);
      case 'seat':
        canvas.drawPath(
          Path()
            ..moveTo(8, 5)
            ..quadraticBezierTo(12, 3, 13, 7)
            ..lineTo(16, 19)
            ..lineTo(24, 19)
            ..quadraticBezierTo(28, 20, 27, 24)
            ..lineTo(14, 24)
            ..quadraticBezierTo(11, 24, 10, 20)
            ..lineTo(7, 8)
            ..quadraticBezierTo(7, 6, 8, 5),
          p,
        );
        line(14, 28, 26, 28);
      case 'more':
        final fill = Paint()..color = color;
        for (var row = 0; row < 2; row++) {
          for (var col = 0; col < 2; col++) {
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(6 + col * 12, 6 + row * 12, 7, 7),
                const Radius.circular(2),
              ),
              fill,
            );
          }
        }
      case 'lock':
      case 'unlock':
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(8, 14, 16, 13),
            const Radius.circular(3),
          ),
          p,
        );
        canvas.drawPath(
          name == 'lock'
              ? (Path()
                  ..moveTo(11, 14)
                  ..lineTo(11, 10)
                  ..cubicTo(11, 3, 21, 3, 21, 10)
                  ..lineTo(21, 14))
              : (Path()
                  ..moveTo(11, 11)
                  ..lineTo(11, 9)
                  ..cubicTo(11, 2, 22, 2, 22, 9)),
          p,
        );
        canvas.drawCircle(const Offset(16, 20), 1.2, Paint()..color = color);
        line(16, 21, 16, 23);
      case 'home':
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(4, 14, 24, 8),
            const Radius.circular(3),
          ),
          tint,
        );
        canvas.drawPath(
          Path()
            ..moveTo(6, 14)
            ..lineTo(9, 7)
            ..lineTo(23, 7)
            ..lineTo(26, 14)
            ..lineTo(28, 17)
            ..lineTo(28, 25)
            ..lineTo(24, 25)
            ..lineTo(24, 22)
            ..lineTo(8, 22)
            ..lineTo(8, 25)
            ..lineTo(4, 25)
            ..lineTo(4, 17)
            ..close(),
          p,
        );
        line(7, 14, 25, 14);
        line(8, 18, 11, 18);
        line(21, 18, 24, 18);
      case 'map':
        canvas.drawCircle(const Offset(16, 16), 12, tint);
        canvas.drawCircle(const Offset(16, 16), 12, p);
        canvas.drawPath(
          Path()
            ..moveTo(20, 11)
            ..lineTo(18, 18)
            ..lineTo(11, 21)
            ..lineTo(14, 14)
            ..close(),
          p,
        );
      case 'trip':
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(5, 5, 5, 13),
            const Radius.circular(2.5),
          ),
          p,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(22, 14, 5, 13),
            const Radius.circular(2.5),
          ),
          p,
        );
        canvas.drawPath(
          Path()
            ..moveTo(7.5, 18)
            ..lineTo(7.5, 24)
            ..quadraticBezierTo(7.5, 28, 14, 28)
            ..quadraticBezierTo(19, 28, 19, 22)
            ..lineTo(19, 9)
            ..quadraticBezierTo(19, 5, 24, 5)
            ..lineTo(24, 10),
          p,
        );
      case 'user':
        canvas.drawCircle(const Offset(16, 10), 5, tint);
        canvas.drawPath(
          Path()
            ..moveTo(5, 27)
            ..lineTo(5, 24)
            ..cubicTo(5, 15, 27, 15, 27, 24)
            ..lineTo(27, 27)
            ..close(),
          tint,
        );
        canvas.drawCircle(const Offset(16, 10), 5, p);
        canvas.drawPath(
          Path()
            ..moveTo(5, 27)
            ..lineTo(5, 24)
            ..cubicTo(5, 15, 27, 15, 27, 24)
            ..lineTo(27, 27)
            ..close(),
          p,
        );
      case 'fuel':
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(6, 4, 13, 24),
            const Radius.circular(2),
          ),
          p,
        );
        line(6, 13, 19, 13);
        canvas.drawPath(
          Path()
            ..moveTo(19, 18)
            ..lineTo(22, 18)
            ..lineTo(22, 25)
            ..cubicTo(22, 29, 27, 29, 27, 24)
            ..lineTo(27, 12)
            ..lineTo(23, 7),
          p,
        );
        line(24, 9, 24, 13);
        line(24, 13, 27, 13);
      default:
        canvas.drawCircle(const Offset(16, 16), 10, p);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.name != name || old.color != color || old.filled != filled;
}

class Glass extends StatelessWidget {
  final bool highContrast;
  final Widget child;
  final double radius;
  final EdgeInsets padding;
  const Glass({
    super.key,
    required this.child,
    this.radius = 28,
    this.highContrast = false,
    this.padding = EdgeInsets.zero,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: premiumSurface(context, radius: radius),
    child: child,
  );
}

class SoftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: premiumSurface(context),
    child: Material(
      type: MaterialType.transparency,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    ),
  );
}

ThemeData appTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final bg = dark ? const Color(0xff0e0f13) : const Color(0xfff5f6f8);
  final surface = dark ? const Color(0xff181a20) : Colors.white;
  final sheet = dark ? const Color(0xff131419) : const Color(0xfff5f6f8);
  final ink = dark ? const Color(0xfff3f4f6) : const Color(0xff20232b);
  final muted = dark ? const Color(0xff9a9fab) : const Color(0xff6d727e);
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: brightness,
      ).copyWith(
        primary: dark ? const Color(0xff4d9dff) : AppColors.primary,
        onPrimary: Colors.white,
        error: dark ? const Color(0xffff7a7f) : const Color(0xffc42b38),
        surface: bg,
        onSurface: ink,
        onSurfaceVariant: muted,
        surfaceContainerLow: surface,
        surfaceContainer: surface,
        surfaceContainerHigh: dark
            ? const Color(0xff262932)
            : const Color(0xffe8ebf0),
        outlineVariant: dark
            ? const Color(0xff2b2e37)
            : const Color(0xffdfe2e8),
      );
  final selectedFill = WidgetStateProperty.resolveWith<Color?>(
    (s) => s.contains(WidgetState.selected) ? AppColors.primary : null,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    scaffoldBackgroundColor: bg,
    colorScheme: scheme,
    fontFamily: appFont,
    fontFamilyFallback: const ['sans-serif'],
    textTheme: ThemeData(brightness: brightness).textTheme.apply(
      bodyColor: ink,
      displayColor: ink,
      fontFamily: appFont,
      fontFamilyFallback: const ['sans-serif'],
    ),
    iconTheme: IconThemeData(color: muted),
    appBarTheme: AppBarTheme(
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 4,
      backgroundColor: bg,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
    ),
    dividerColor: scheme.outlineVariant,
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: sheet,
      modalBackgroundColor: sheet,
      surfaceTintColor: Colors.transparent,
      modalBarrierColor: Colors.black.withValues(alpha: .58),
      dragHandleColor: scheme.outline,
      dragHandleSize: const Size(36, 4),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: .58),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: ink,
      titleTextStyle: TextStyle(
        fontFamily: appFont,
        fontFamilyFallback: const ['sans-serif'],
        fontSize: 14,
        color: ink,
      ),
      subtitleTextStyle: TextStyle(
        fontFamily: appFont,
        fontFamilyFallback: const ['sans-serif'],
        fontSize: 12,
        height: 1.4,
        color: muted,
      ),
    ),
    switchTheme: SwitchThemeData(
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? AppColors.primary
            : dark
            ? const Color(0xff474b57)
            : const Color(0xff858b99),
      ),
    ),
    sliderTheme: SliderThemeData(
      trackHeight: 6,
      activeTrackColor: scheme.primary,
      inactiveTrackColor: scheme.surfaceContainerHigh,
      thumbColor: Colors.white,
      activeTickMarkColor: Colors.transparent,
      inactiveTickMarkColor: Colors.transparent,
    ),
    chipTheme: ChipThemeData(
      showCheckmark: false,
      backgroundColor: scheme.surfaceContainerHigh,
      selectedColor: AppColors.primary,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      labelStyle: TextStyle(
        fontFamily: appFont,
        fontFamilyFallback: const ['sans-serif'],
        fontSize: 13,
        color: ink,
      ),
      secondaryLabelStyle: const TextStyle(
        fontFamily: appFont,
        fontFamilyFallback: ['sans-serif'],
        fontSize: 13,
        color: Colors.white,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: scheme.surfaceContainerHigh,
        foregroundColor: ink,
        side: BorderSide.none,
        minimumSize: const Size(64, 52),
        shape: const StadiumBorder(),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: scheme.primary),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      headerForegroundColor: ink,
      weekdayStyle: TextStyle(
        fontFamily: appFont,
        fontFamilyFallback: const ['sans-serif'],
        color: muted,
      ),
      dayBackgroundColor: selectedFill,
      todayBackgroundColor: selectedFill,
      todayForegroundColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Colors.white : scheme.primary,
      ),
      todayBorder: BorderSide.none,
      yearBackgroundColor: selectedFill,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: surface,
      dialHandColor: AppColors.primary,
      dialBackgroundColor: scheme.surfaceContainerHigh,
      hourMinuteColor: WidgetStateColor.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? AppColors.primary
            : scheme.surfaceContainerHigh,
      ),
      hourMinuteTextColor: WidgetStateColor.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Colors.white : ink,
      ),
      dayPeriodColor: WidgetStateColor.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? AppColors.primary
            : Colors.transparent,
      ),
      dayPeriodTextColor: WidgetStateColor.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Colors.white : muted,
      ),
      dayPeriodBorderSide: BorderSide(color: scheme.outlineVariant),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      hintStyle: TextStyle(color: muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      // Filled shape keeps floating labels inside the field.
      border: UnderlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ink,
        foregroundColor: bg,
        minimumSize: const Size.fromHeight(54),
        textStyle: const TextStyle(
          fontFamily: appFont,
          fontFamilyFallback: ['sans-serif'],
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        shape: const StadiumBorder(),
      ),
    ),
  );
}
