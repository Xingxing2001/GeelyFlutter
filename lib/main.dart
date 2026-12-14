import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'dart:async';
import 'services/app_log.dart';
import 'api/geely_client.dart';
import 'models/app_state.dart';
import 'ui/design.dart';
import 'ui/cabin_assets.dart';
import 'ui/car_view.dart';
import 'ui/home_page.dart';
import 'ui/login_page.dart';
import 'ui/profile_page.dart';
import 'ui/map_page.dart';
import 'ui/trip_pages.dart';
import 'ui/feedback.dart';
import 'ui/control_notice_host.dart';
import 'ui/app_background.dart';
import 'ui/owner_hub.dart';
import 'ui/record_pages.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(AppLog.instance.initialize());
  AppLog.instance.lifecycle('startup');
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(XingyueApp(state: AppState(GeelyClient())..initialize()));
}

class XingyueApp extends StatefulWidget {
  final AppState state;
  const XingyueApp({super.key, required this.state});
  @override
  State<XingyueApp> createState() => _XingyueAppState();
}

class _XingyueAppState extends State<XingyueApp> with WidgetsBindingObserver {
  AppState get state => widget.state;
  final _cabinCache = CabinModelCache();
  bool _startedWarmup = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_startedWarmup) {
      _startedWarmup = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_cabinCache.warm(context));
      });
    }
  }

  static const _appearanceChannel = MethodChannel('xingyue/appearance');
  Brightness? _nativeBrightness;
  bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  void _nativeTheme(dynamic value) {
    final brightness = value == 'dark'
        ? Brightness.dark
        : value == 'light'
        ? Brightness.light
        : null;
    if (mounted && brightness != null && brightness != _nativeBrightness) {
      setState(() => _nativeBrightness = brightness);
    }
  }

  Future<void> _readSystemTheme() async {
    if (!_android) return;
    try {
      _nativeTheme(await _appearanceChannel.invokeMethod<String>('brightness'));
    } on PlatformException {
      /* Use Flutter's platform brightness. */
    } on MissingPluginException {
      /* Other platforms and widget tests. */
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_android) {
      _appearanceChannel.setMethodCallHandler((call) async {
        if (call.method == 'changed') _nativeTheme(call.arguments);
      });
      unawaited(_readSystemTheme());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cabinCache.dispose();
    if (_android) _appearanceChannel.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    if (mounted) setState(() {});
    unawaited(_readSystemTheme());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState value) {
    if (value == AppLifecycleState.resumed && mounted) {
      setState(() {});
      unawaited(_readSystemTheme());
    }
  }

  ThemeMode get effectiveMode => state.appearance.mode == ThemeMode.system
      ? ((_nativeBrightness ??
                    WidgetsBinding
                        .instance
                        .platformDispatcher
                        .platformBrightness) ==
                Brightness.dark
            ? ThemeMode.dark
            : ThemeMode.light)
      : state.appearance.mode;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([state.appearance, state]),
    builder: (context, _) => MaterialApp(
      key: ValueKey('auth:${state.authGeneration}'),
      navigatorKey: stateNavigator(state),
      title: 'Geely Relay',
      builder: (context, child) => AppearanceScope(
        store: state.appearance,
        child: AuthNoticeHost(
          state: state,
          child: ControlNoticeHost(
            state: state,
            navigatorKey: stateNavigator(state),
            child: child!,
          ),
        ),
      ),
      debugShowCheckedModeBanner: false,
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      themeMode: effectiveMode,
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      home: ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          if (state.starting) {
            return const Scaffold(body: Center(child: BrandLogo(width: 190)));
          }
          return state.loggedIn
              ? AppShell(state: state)
              : LoginPage(state: state);
        },
      ),
    ),
  );
}

class AppShell extends StatefulWidget {
  final AppState state;
  const AppShell({super.key, required this.state});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int tab = 2;
  final Set<int> visited = {2};
  bool fuelPromptShowing = false;
  Timer? polling;
  bool resumed = true;
  void checkFuelReminder() {
    final s = widget.state;
    if (!mounted ||
        fuelPromptShowing ||
        !resumed ||
        !s.loggedIn ||
        s.busy ||
        s.vin.isEmpty) {
      return;
    }
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final event = s.garage
        .fuelEvents(s.vin)
        .where((e) => e['prompted'] != true)
        .firstOrNull;
    if (event == null) return;
    fuelPromptShowing = true;
    final vin = s.vin, scope = s.garage.accountKey;
    bool valid() =>
        mounted && s.loggedIn && s.vin == vin && s.garage.accountKey == scope;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        if (!valid()) return;
        await s.garage.markFuelPrompted(vin, '${event['id']}');
        if (!mounted || !valid()) return;
        final route = DialogRoute<bool>(
          context: context,
          builder: (d) => AppDialog(
            title: '检测到您加油了',
            message:
                '油量从 ${event['beforePercent']}% 升至 ${event['afterPercent']}%，是否录入加油量和付款金额？',
            cancel: '稍后',
            action: '录入',
            onCancel: () => Navigator.pop(d, false),
            onAction: () => Navigator.pop(d, true),
          ),
        );
        void changed() {
          if (!valid() && route.isActive) {
            route.navigator?.removeRoute(route, false);
          }
        }

        s.addListener(changed);
        bool? accepted;
        try {
          if (!mounted) return;
          accepted = await Navigator.of(context).push(route);
        } finally {
          s.removeListener(changed);
        }
        if (accepted == true && mounted && valid()) {
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  RecordsPage(state: s, fuel: true, initialEvent: event),
            ),
          );
        }
      } catch (_) {
      } finally {
        fuelPromptShowing = false;
      }
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.state.addListener(checkFuelReminder);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        checkFuelReminder();
      }
    });
    polling = Timer.periodic(const Duration(seconds: 30), (_) {
      if (resumed && widget.state.loggedIn) {
        widget.state.reload();
      }
    });
  }

  @override
  void dispose() {
    TopNotice.clear();
    carFlash.value = null;
    widget.state.removeListener(checkFuelReminder);
    polling?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    resumed = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.resumed && widget.state.loggedIn) {
      widget.state.reload(renew: true);
    }
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value:
        (Theme.of(context).brightness == Brightness.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark)
            .copyWith(
              systemNavigationBarColor: Theme.of(
                context,
              ).scaffoldBackgroundColor,
              systemNavigationBarIconBrightness:
                  Theme.of(context).brightness == Brightness.dark
                  ? Brightness.light
                  : Brightness.dark,
            ),
    child: Scaffold(
      extendBody: true,
      body: IndexedStack(
        sizing: StackFit.expand,
        index: tab,
        children: [
          if (visited.contains(0))
            TickerMode(
              enabled: tab == 0,
              child: MapPage(
                key: ValueKey(widget.state.vin),
                state: widget.state,
              ),
            )
          else
            const SizedBox.expand(),
          if (visited.contains(1))
            TripsPage(state: widget.state)
          else
            const SizedBox.expand(),
          HomePage(
            state: widget.state,
            onProfile: () => setState(() {
              tab = 4;
              visited.add(tab);
            }),
          ),
          OwnerHub(state: widget.state),
          ProfilePage(state: widget.state),
        ],
      ),
      bottomNavigationBar: Material(
        color: Theme.of(context).scaffoldBackgroundColor,
        shape: Border(
          top: BorderSide(
            width: .6,
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 68,
            child: Row(
              children: [
                for (final entry in [
                  'map',
                  'trip',
                  'home',
                  'wheel',
                  'user',
                ].asMap().entries)
                  Expanded(
                    child: Semantics(
                      label: ['地图', '行程', '爱车', '用车', '我的'][entry.key],
                      selected: entry.key == tab,
                      button: true,
                      excludeSemantics: true,
                      onTap: () => setState(() {
                        tab = entry.key;
                        visited.add(tab);
                      }),
                      child: InkWell(
                        // No rectangular ripple, hover or focus block.
                        splashFactory: NoSplash.splashFactory,
                        overlayColor: const WidgetStatePropertyAll(
                          Colors.transparent,
                        ),
                        onTap: () => setState(() {
                          tab = entry.key;
                          visited.add(tab);
                        }),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AnimatedScale(
                              duration: const Duration(milliseconds: 200),
                              curve: Curves.easeOutBack,
                              scale: entry.key == tab ? 1.1 : 1,
                              child: LineIcon(
                                entry.value,
                                size: 26,
                                filled: entry.key == tab,
                                color: entry.key == tab
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              ['地图', '行程', '爱车', '用车', '我的'][entry.key],
                              style: type(
                                11,
                                color: entry.key == tab
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                weight: entry.key == tab
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class AuthNoticeHost extends StatefulWidget {
  final AppState state;
  final Widget child;
  const AuthNoticeHost({super.key, required this.state, required this.child});
  @override
  State<AuthNoticeHost> createState() => _AuthNoticeHostState();
}

class _AuthNoticeHostState extends State<AuthNoticeHost> {
  @override
  void initState() {
    super.initState();
    check();
  }

  @override
  void didUpdateWidget(AuthNoticeHost old) {
    super.didUpdateWidget(old);
    check();
  }

  @override
  void dispose() {
    TopNotice.clear();
    super.dispose();
  }

  void check() {
    if (widget.state.authNotice == null) return;
    final text = widget.state.authNotice!;
    widget.state.authNotice = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Use navigator's overlay context, after old account routes were disposed.
      final nav = stateNavigator(widget.state).currentState;
      final overlay = nav?.overlay;
      if (overlay != null) {
        TopNotice.show(
          overlay.context,
          text,
          success: text.endsWith('成功'),
          targetOverlay: overlay,
          compact: true,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

final _navigatorKeys = Expando<Map<int, GlobalKey<NavigatorState>>>();
GlobalKey<NavigatorState> stateNavigator(AppState state) {
  final keys = _navigatorKeys[state] ??= {};
  return keys[state.authGeneration] ??= GlobalKey<NavigatorState>();
}
