import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import '../models/geo.dart';
import '../services/amap_service.dart';
import 'components.dart';

class AmapView extends StatefulWidget {
  final AmapService service;
  final GeoPoint? point;
  final bool interactive;
  final void Function(GeoPoint)? onPicked;
  final void Function(WebViewController)? onReady;
  const AmapView({
    super.key,
    required this.service,
    this.point,
    this.interactive = true,
    this.onPicked,
    this.onReady,
  });
  @override
  State<AmapView> createState() => AmapViewState();
}

class AmapViewState extends State<AmapView> {
  WebViewController? controller;
  String? error;
  bool dark = false;
  GeoPoint? bootPoint;
  bool ready = false;
  bool loaded = false;
  bool _disposed = false;
  @override
  void initState() {
    super.initState();
    start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = Theme.of(context).brightness == Brightness.dark;
    if (next != dark) {
      dark = next;
      applyMapTheme();
    }
  }

  void applyMapTheme() {
    controller?.setBackgroundColor(const Color(0xffeef0f3));
    if (ready) {
      controller?.runJavaScript('setMapTheme($dark);').catchError((_) {});
    }
  }

  Future<void> start() async {
    if (WebViewPlatform.instance == null) {
      if (mounted) setState(() => error = '当前设备不支持地图组件');
      return;
    }
    try {
      if (widget.service.config.isEmpty) {
        await widget.service.initialize();
      }
      final html = await rootBundle.loadString('assets/maps/map.html');
      if (!mounted || _disposed) {
        return;
      }
      late final WebViewController c;
      c = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(const Color(0xffeef0f3))
        ..addJavaScriptChannel(
          'MapBridge',
          onMessageReceived: (m) {
            // Ignore a page that a retry has replaced.
            if (!mounted || _disposed || !identical(controller, c)) {
              return;
            }
            try {
              final j = jsonDecode(m.message);
              if (j['type'] == 'ready') {
                setState(() {
                  ready = true;
                  error = null;
                });
                applyMapTheme();
                if (widget.point != null) {
                  command('setCar', widget.point!.json());
                  if (bootPoint == null) command('centerCar', null);
                }
                widget.onReady?.call(controller!);
              } else if (j['type'] == 'error') {
                setState(() => error = '${j['message']}');
              } else if (j['type'] == 'picked') {
                final a = (j['lat'] as num).toDouble(),
                    b = (j['lon'] as num).toDouble();
                if (a.abs() <= 90 && b.abs() <= 180) {
                  widget.onPicked?.call(GeoPoint(a, b));
                }
              }
            } catch (_) {}
          },
        )
        ..setNavigationDelegate(
          NavigationDelegate(
            onNavigationRequest: (request) {
              final u = Uri.tryParse(request.url);
              final h = u?.host ?? '';
              return u?.scheme == 'https' &&
                      (h == 'webapi.amap.com' ||
                          h.endsWith('.amap.com') ||
                          h.endsWith('.autonavi.com'))
                  ? NavigationDecision.navigate
                  : NavigationDecision.prevent;
            },
            onPageFinished: (_) async {
              if (loaded) {
                return;
              }
              loaded = true;
              // Normally already started by the inlined call; harmless twice.
              await controller?.runJavaScript(
                'initialize(${jsonEncode({'webKey': widget.service.config['webKey'], 'securityJsCode': widget.service.config['securityJsCode'], 'dark': dark, 'interactive': widget.interactive})},${jsonEncode(widget.point?.json())});',
              );
            },
          ),
        );
      controller = c;
      // Start the SDK while parsing instead of after the page has finished.
      bootPoint = widget.point;
      final boot = jsonEncode({
        'webKey': widget.service.config['webKey'],
        'securityJsCode': widget.service.config['securityJsCode'],
        'dark': dark,
        'interactive': widget.interactive,
      }).replaceAll('<', r'\u003c');
      final page = html.replaceFirst(
        '/*BOOT*/',
        'initialize($boot,${jsonEncode(bootPoint?.json())});',
      );
      await c.loadHtmlString(page, baseUrl: 'https://webapi.amap.com/');
      if (mounted) {
        setState(() {});
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = '地图加载失败，请重试');
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    controller
        ?.runJavaScript('if(typeof map!=="undefined" && map){map.destroy();}')
        .catchError((_) {});
    controller?.removeJavaScriptChannel('MapBridge').catchError((_) {});
    super.dispose();
  }

  @override
  void didUpdateWidget(AmapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (ready && widget.point != null) {
      controller?.runJavaScript('setCar(${jsonEncode(widget.point!.json())});');
      if (!widget.interactive || oldWidget.point == null) {
        controller?.runJavaScript('centerCar();');
      }
    }
  }

  Future<void> command(String fn, dynamic value) async {
    if (ready) {
      await controller?.runJavaScript('$fn(${jsonEncode(value)});');
    }
  }

  @override
  Widget build(BuildContext c) => Stack(
    children: [
      if (controller != null)
        Positioned.fill(
          child: WebViewWidget.fromPlatformCreationParams(
            params: WebViewPlatform.instance is AndroidWebViewPlatform
                ? AndroidWebViewWidgetCreationParams(
                    controller: controller!.platform,
                    displayWithHybridComposition: true,
                  )
                : PlatformWebViewWidgetCreationParams(
                    controller: controller!.platform,
                  ),
          ),
        ),
      if (!ready && error == null)
        Positioned.fill(
          child: ColoredBox(
            color: const Color(0xffeef0f3),
            child: const _MapSkeleton(),
          ),
        ),
      if (error != null)
        Positioned.fill(
          child: ColoredBox(
            color: Theme.of(c).scaffoldBackgroundColor,
            child: Center(
              child: !widget.interactive
                  ? const Icon(Icons.map_outlined, size: 28)
                  : EmptyView(
                      '地图暂不可用',
                      error!,
                      onRetry: () {
                        setState(() {
                          ready = false;
                          loaded = false;
                          error = null;
                        });
                        start();
                      },
                    ),
            ),
          ),
        ),
    ],
  );
}

/// Quiet street grid shown until the map is interactive.
class _MapSkeleton extends StatelessWidget {
  const _MapSkeleton();
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CustomPaint(
      painter: _StreetPainter(Colors.white),
      child: Center(
        child: Semantics(
          label: '正在加载地图',
          child: SizedBox.square(
            dimension: 28,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: colors.primary,
            ),
          ),
        ),
      ),
    );
  }
}

class _StreetPainter extends CustomPainter {
  final Color color;
  _StreetPainter(this.color);
  @override
  void paint(Canvas c, Size s) {
    c.clipRect(Offset.zero & s);
    c.translate(s.width / 2, s.height / 2);
    c.rotate(-.32);
    for (var i = -8; i <= 8; i++) {
      final p = Paint()
        ..color = color.withValues(alpha: i % 3 == 0 ? .9 : .45)
        ..strokeWidth = i % 3 == 0 ? 9 : 4;
      c.drawLine(Offset(i * 92, -1200), Offset(i * 92, 1200), p);
      c.drawLine(Offset(-1200, i * 78), Offset(1200, i * 78), p);
    }
  }

  @override
  bool shouldRepaint(_StreetPainter old) => old.color != color;
}

/// Starts the WebView engine and fills its cache before the map is opened.
WebViewController? _warm;
void warmUpMap(AmapService service) {
  if (_warm != null ||
      WebViewPlatform.instance == null ||
      '${service.config['webKey'] ?? ''}'.isEmpty) {
    return;
  }
  try {
    final key = Uri.encodeComponent('${service.config['webKey']}');
    _warm = WebViewController()..setJavaScriptMode(JavaScriptMode.unrestricted);
    _warm!
        .loadHtmlString(
          '<script src="https://webapi.amap.com/maps?v=2.0&key=$key"></script>',
          baseUrl: 'https://webapi.amap.com/',
        )
        .catchError((_) {});
  } catch (_) {
    // Only an optimisation.
  }
}
