import 'package:material_ui/material_ui.dart';
import '../api/geely_client.dart';
import '../models/app_state.dart';
import 'components.dart';
import 'design.dart';
import 'map_page.dart';
import 'amap_view.dart';
import 'control_pages.dart';

class HomeContextCards extends StatefulWidget {
  final AppState state;
  final bool loadMap;
  const HomeContextCards({super.key, required this.state, this.loadMap = true});
  @override
  State<HomeContextCards> createState() => _HomeContextCardsState();
}

class _HomeContextCardsState extends State<HomeContextCards>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  late bool _mapStarted;
  Json? weather;
  bool weatherFailed = false;
  String? location;
  int generation = 0;
  AppState get state => widget.state;
  @override
  void initState() {
    super.initState();
    _mapStarted = widget.loadMap;
    load();
  }

  @override
  void didUpdateWidget(HomeContextCards old) {
    super.didUpdateWidget(old);
    _mapStarted = _mapStarted || widget.loadMap;
    load();
  }

  void load({bool refresh = false}) {
    final point = state.point;
    final key = point == null
        ? null
        : '${state.authGeneration}:${state.vin}:${point.lat.toStringAsFixed(5)},${point.lon.toStringAsFixed(5)}';
    if (!refresh && key == location) return;
    location = key;
    final id = ++generation;
    weather = null;
    weatherFailed = false;
    if (point == null || !state.loggedIn) return;
    bool valid() =>
        mounted &&
        id == generation &&
        state.loggedIn &&
        location == key &&
        key!.startsWith('${state.authGeneration}:${state.vin}:');
    state.amap
        .weatherAt(point.lat, point.lon, refresh: refresh)
        .then((value) {
          if (valid()) setState(() => weather = value);
        })
        .catchError((Object _) {
          if (valid()) setState(() => weatherFailed = true);
        });
  }

  @override
  void dispose() {
    generation++;
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    super.build(c);
    final colors = Theme.of(c).colorScheme;
    final point = state.point;
    final report = DateTime.tryParse('${weather?['reporttime']}');
    String reading(String key) {
      final value = weather?[key];
      return value == null || '$value'.isEmpty ? '—' : '$value';
    }

    final title = state.address == '暂无定位数据' || state.address.isEmpty
        ? '车辆当前位置'
        : state.address;
    final mapCard = _card(
      c,
      onTap: point == null
          ? null
          : () => pushPage(c, MapPage(state: state, standalone: true)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 122,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: colors.surfaceContainerHigh),
                if (point != null && _mapStarted)
                  IgnorePointer(
                    child: AmapView(
                      key: ValueKey(
                        'mini-map-${state.authGeneration}-${state.vin}',
                      ),
                      service: state.amap,
                      point: point,
                      interactive: false,
                    ),
                  )
                else
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          color: mutedOf(c),
                          size: 26,
                        ),
                        const SizedBox(height: 6),
                        Text('暂无车辆位置', style: type(11, color: mutedOf(c))),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: type(13, weight: FontWeight.w500),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        point == null ? '等待车辆同步' : '车辆上报位置',
                        style: type(10, color: mutedOf(c)),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: mutedOf(c),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final weatherCard = _card(
      c,
      onTap: () {
        setState(() => load(refresh: true));
      },
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    weather?['city']?.toString() ?? '当地天气',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type(12, color: mutedOf(c)),
                  ),
                ),
                Icon(
                  _weatherIcon(reading('weather')),
                  color: colors.primary,
                  size: 23,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              '${reading('temperature')}°',
              style: type(35, weight: FontWeight.w400),
            ),
            const SizedBox(height: 3),
            Text(
              weather != null
                  ? reading('weather')
                  : point == null
                  ? '等待车辆位置'
                  : weatherFailed
                  ? '点击重试'
                  : '正在获取',
              style: type(12, color: mutedOf(c)),
            ),
            const SizedBox(height: 14),
            Text(
              '${reading('winddirection')}风 ${reading('windpower')}级',
              style: type(11, color: mutedOf(c)),
            ),
            const SizedBox(height: 5),
            Text(
              '湿度 ${reading('humidity')}%',
              style: type(11, color: mutedOf(c)),
            ),
            const SizedBox(height: 10),
            Text(
              report == null
                  ? '高德天气'
                  : '高德 · ${report.hour.toString().padLeft(2, '0')}:${report.minute.toString().padLeft(2, '0')} 更新',
              style: type(9, color: mutedOf(c)),
            ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Container(
            width: 28,
            height: 3,
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: colors.outlineVariant,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Text('车辆管理', style: type(16, weight: FontWeight.w500)),
            ),
            IconButton(
              tooltip: '指令记录',
              onPressed: () => pushPage(c, CommandHistoryPage(state: state)),
              icon: const Icon(Icons.history_rounded, size: 21),
            ),
          ],
        ),
        ControlEntryCards(state: state),
        const SizedBox(height: 18),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 6, child: mapCard),
              const SizedBox(width: 10),
              Expanded(flex: 4, child: weatherCard),
            ],
          ),
        ),
      ],
    );
  }

  Widget _card(BuildContext c, {required Widget child, VoidCallback? onTap}) =>
      Material(
        color: Theme.of(c).brightness == Brightness.dark
            ? const Color(0xff181a20)
            : Colors.white,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: child),
      );
  IconData _weatherIcon(String value) => value.contains('雨')
      ? Icons.umbrella_outlined
      : value.contains('雪')
      ? Icons.ac_unit_rounded
      : value.contains('云') || value.contains('阴')
      ? Icons.cloud_outlined
      : value.contains('晴')
      ? Icons.wb_sunny_outlined
      : Icons.cloud_outlined;
}
