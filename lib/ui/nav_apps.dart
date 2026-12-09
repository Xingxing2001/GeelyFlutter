import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'components.dart';
import 'design.dart';

class NavApp {
  final String id, name, package;
  final Color color;
  final String mark;
  const NavApp(this.id, this.name, this.package, this.color, this.mark);
}

const navApps = [
  NavApp('amap', '高德地图', 'com.autonavi.minimap', Color(0xff1a7cff), '高'),
  NavApp('tencent', '腾讯地图', 'com.tencent.map', Color(0xff14a06f), '腾'),
  NavApp('baidu', '百度地图', 'com.baidu.BaiduMap', Color(0xff3a52e0), '百'),
  NavApp(
    'google',
    '谷歌地图',
    'com.google.android.apps.maps',
    Color(0xff2f8f4e),
    'G',
  ),
];

/// Real launcher icons of installed apps. Null where the platform cannot say.
Future<Map<String, Uint8List>?> installedIcons() async {
  try {
    final raw = await const MethodChannel('xingyue/apps')
        .invokeMapMethod<String, Uint8List>('icons', {
          'packages': [for (final a in navApps) a.package],
        })
        .timeout(const Duration(seconds: 2));
    return raw;
  } catch (_) {
    return null;
  }
}

Future<String?> chooseNavApp(BuildContext context) async {
  final icons = await installedIcons();
  if (!context.mounted) return null;
  final apps = [...navApps];
  if (icons != null) {
    bool has(NavApp a) => icons.containsKey(a.package);
    apps
      ..clear()
      ..addAll(navApps.where(has))
      ..addAll(navApps.where((a) => !has(a)));
  }
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SheetHeader('选择导航应用'),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final a in apps)
                    Expanded(
                      child: Semantics(
                        button: true,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => Navigator.pop(c, a.id),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Column(
                              children: [
                                _icon(a, icons?[a.package]),
                                const SizedBox(height: 10),
                                Text(a.name, style: type(13)),
                                if (icons != null &&
                                    !icons.containsKey(a.package)) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    '网页版',
                                    style: type(11, color: mutedOf(c)),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _icon(NavApp a, Uint8List? bytes) => ClipRRect(
  borderRadius: BorderRadius.circular(15),
  child: SizedBox.square(
    dimension: 58,
    child: bytes == null
        ? DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color.lerp(a.color, Colors.white, .22)!, a.color],
              ),
            ),
            child: Center(
              child: ExcludeSemantics(
                child: Text(
                  a.mark,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    fontSize: 26,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          )
        : Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true),
  ),
);
