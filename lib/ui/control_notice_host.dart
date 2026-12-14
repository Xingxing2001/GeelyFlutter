import 'package:material_ui/material_ui.dart';
import '../models/app_state.dart';
import 'feedback.dart';

/// Command feedback belongs to the signed-in app, not the page that sent it.
class ControlNoticeHost extends StatefulWidget {
  final AppState state;
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;
  const ControlNoticeHost({
    super.key,
    required this.state,
    required this.navigatorKey,
    required this.child,
  });
  @override
  State<ControlNoticeHost> createState() => _ControlNoticeHostState();
}

class _ControlNoticeHostState extends State<ControlNoticeHost>
    with WidgetsBindingObserver {
  bool scheduled = false;
  bool get resumed =>
      WidgetsBinding.instance.lifecycleState == null ||
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.state.addListener(check);
    check();
  }

  @override
  void didUpdateWidget(ControlNoticeHost old) {
    super.didUpdateWidget(old);
    if (old.state != widget.state) {
      old.state.removeListener(check);
      widget.state.addListener(check);
    }
    check();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) check();
  }

  void check() {
    if (!mounted ||
        !resumed ||
        scheduled ||
        widget.state.controlNotice == null) {
      return;
    }
    scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      scheduled = false;
      if (!mounted || !resumed) return;
      final state = widget.state, notice = state.controlNotice;
      if (notice == null) return;
      if (!state.loggedIn ||
          notice.vin != state.vin ||
          notice.accountKey != state.garage.accountKey ||
          notice.generation != state.authGeneration) {
        state.controlNotice = null;
        return;
      }
      final overlay = widget.navigatorKey.currentState?.overlay;
      if (overlay == null) return;
      state.controlNotice = null;
      TopNotice.show(
        overlay.context,
        notice.message,
        success: notice.success,
        targetOverlay: overlay,
      );
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    widget.state.removeListener(check);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
