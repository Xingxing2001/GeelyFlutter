import 'dart:async';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'design.dart';

enum FeedbackTone { info, danger }

/// Native-feeling alert: centred copy, hairlines and full-width text actions.
class AppDialog extends StatelessWidget {
  final String title;
  final String? message;
  final FeedbackTone tone;
  final String action;
  final String? cancel;
  final VoidCallback onAction;
  final VoidCallback? onCancel;
  const AppDialog({
    super.key,
    required this.title,
    required this.action,
    required this.onAction,
    this.message,
    this.tone = FeedbackTone.info,
    this.cancel,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget button(
      String label,
      Color color,
      FontWeight weight,
      VoidCallback? f,
    ) => Expanded(
      child: TextButton(
        style: TextButton.styleFrom(
          foregroundColor: color,
          minimumSize: const Size.fromHeight(54),
          padding: const EdgeInsets.all(8),
          shape: const RoundedRectangleBorder(),
        ),
        onPressed: f,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: type(17, weight: weight),
        ),
      ),
    );
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 44, vertical: 24),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 310),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          title,
                          textAlign: TextAlign.center,
                          style: type(17, weight: FontWeight.w600),
                        ),
                      ),
                      if (message != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          message!,
                          textAlign: TextAlign.center,
                          style: type(
                            15,
                            color: mutedOf(context),
                          ).copyWith(height: 1.5),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            Divider(height: 1, thickness: .6, color: colors.outlineVariant),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (cancel != null) ...[
                    button(
                      cancel!,
                      colors.onSurface,
                      FontWeight.w400,
                      onCancel,
                    ),
                    VerticalDivider(
                      width: 1,
                      thickness: .6,
                      color: colors.outlineVariant,
                    ),
                  ],
                  button(
                    action,
                    tone == FeedbackTone.danger ? colors.error : colors.primary,
                    FontWeight.w600,
                    onAction,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dark HUD tile shared by loading and success.
class HudBox extends StatelessWidget {
  final Widget icon;
  final String text;
  const HudBox({super.key, required this.icon, required this.text});
  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xff4a4c55),
    borderRadius: BorderRadius.circular(14),
    child: Container(
      constraints: const BoxConstraints(
        minWidth: 132,
        minHeight: 128,
        maxWidth: 190,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          icon,
          const SizedBox(height: 14),
          Text(
            text,
            textAlign: TextAlign.center,
            style: type(15, color: Colors.white).copyWith(height: 1.35),
          ),
        ],
      ),
    ),
  );
}

Future<bool> confirm(
  BuildContext c,
  String title,
  String message, {
  String action = '确认',
  bool danger = false,
}) async =>
    await showDialog<bool>(
      context: c,
      builder: (d) => AppDialog(
        title: title,
        message: message,
        tone: danger ? FeedbackTone.danger : FeedbackTone.info,
        cancel: '取消',
        action: action,
        onCancel: () => Navigator.pop(d, false),
        onAction: () => Navigator.pop(d, true),
      ),
    ) ??
    false;

Future<void> showMessage(
  BuildContext c,
  String title,
  String message, {
  String action = '知道了',
}) => showDialog<void>(
  context: c,
  builder: (d) => AppDialog(
    title: title,
    message: message,
    action: action,
    onAction: () => Navigator.pop(d),
  ),
);

/// Header shared by bottom sheets.
class SheetHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const SheetHeader(this.title, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 2, 12, 14),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: type(20, weight: FontWeight.w600)),
            ),
          ),
          ?trailing,
        ],
      ),
    ),
  );
}

void toast(BuildContext c, String s, {bool? success}) =>
    TopNotice.show(c, s, success: success);

const _noticeTransition = Duration(milliseconds: 150);

/// One short notice above every route. Any new touch dismisses it, and the
/// same touch continues to the underlying page.
class TopNotice {
  static OverlayEntry? _entry;
  static Timer? _timer;
  static bool _watchingTouches = false;
  static void _onPointer(PointerEvent event) {
    if (event is PointerDownEvent) clear();
  }

  static void clear() {
    _timer?.cancel();
    _timer = null;
    _entry?.remove();
    _entry = null;
    if (_watchingTouches) {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
      _watchingTouches = false;
    }
  }

  static void show(
    BuildContext context,
    String message, {
    bool? success,
    OverlayState? targetOverlay,
    bool compact = false,
  }) {
    clear();
    final overlay = targetOverlay ?? Overlay.of(context, rootOverlay: true);
    final leaving = ValueNotifier(false);
    final entry = OverlayEntry(
      builder: (_) => _Notice(
        message: message,
        success: success,
        leaving: leaving,
        compact: compact,
      ),
    );
    _entry = entry;
    overlay.insert(entry);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    _watchingTouches = true;
    final ms = MediaQuery.maybeOf(context)?.accessibleNavigation == true
        ? 4000
        : success == false
        ? 1800
        : 1200;
    _timer = Timer(Duration(milliseconds: ms), () {
      if (!identical(_entry, entry)) return;
      leaving.value = true;
      _timer = Timer(_noticeTransition, clear);
    });
  }
}

class _Notice extends StatelessWidget {
  final String message;
  final bool? success;
  final bool compact;
  final ValueNotifier<bool> leaving;
  const _Notice({
    required this.message,
    required this.leaving,
    this.success,
    this.compact = false,
  });
  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: IgnorePointer(
      child: ValueListenableBuilder(
        valueListenable: leaving,
        builder: (context, gone, child) => TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: gone ? 0 : 1),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : _noticeTransition,
          curve: Curves.easeOut,
          builder: (_, t, child) => Opacity(
            opacity: t,
            child: Transform.scale(scale: .92 + .08 * t, child: child),
          ),
          child: child,
        ),
        child: Align(
          alignment: const Alignment(0, -.08),
          child: Semantics(
            liveRegion: true,
            child: success == true && !compact
                ? HudBox(
                    icon: const Icon(
                      Icons.check_rounded,
                      size: 50,
                      color: Colors.white,
                    ),
                    text: message,
                  )
                : Material(
                    color: const Color(0xff4a4c55),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 270),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                      child: Text(
                        message,
                        textAlign: TextAlign.center,
                        style: type(
                          15,
                          color: Colors.white,
                        ).copyWith(height: 1.4),
                      ),
                    ),
                  ),
          ),
        ),
      ),
    ),
  );
}
