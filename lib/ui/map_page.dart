import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../api/geely_client.dart';
import '../models/app_state.dart';
import '../models/geo.dart';
import 'amap_view.dart';
import 'car_view.dart';
import 'components.dart';
import 'design.dart';
import 'fence_pages.dart';
import 'nav_apps.dart';

class MapPage extends StatefulWidget {
  final AppState state;
  final bool standalone;
  const MapPage({super.key, required this.state, this.standalone = false});
  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> with WidgetsBindingObserver {
  final map = GlobalKey<AmapViewState>();
  final search = TextEditingController();
  Timer? timer;
  List<Json> results = [];
  int generation = 0;
  bool searching = false, satellite = false, traffic = false, routing = false;
  GeoPoint? destination;
  String? placeName;
  Json? route;
  bool walking = false;
  AppState get state => widget.state;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  // The Scaffold hides the keyboard inset from its body.
  @override
  void didChangeMetrics() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    search.dispose();
    generation++;
    super.dispose();
  }

  Future<void> lookup(String value) async {
    final id = ++generation;
    if (value.trim().isEmpty) {
      setState(() {
        results = [];
        searching = false;
      });
      return;
    }
    setState(() => searching = true);
    try {
      final point = state.point;
      final data = await state.amap.search(
        value,
        lat: point?.lat,
        lon: point?.lon,
      );
      if (mounted && id == generation) {
        setState(() => results = data);
      }
    } catch (e) {
      if (mounted && id == generation) {
        toast(context, '$e', success: false);
      }
    } finally {
      if (mounted && id == generation) {
        setState(() => searching = false);
      }
    }
  }

  Future<void> phone() async {
    try {
      final p = await state.amap.phoneLocation();
      final point = GeoPoint.fromGps(p.latitude, p.longitude);
      await map.currentState?.command('setPhone', point.json());
    } catch (e) {
      if (mounted) {
        toast(context, '$e', success: false);
      }
    }
  }

  Future<void> plan(bool walk) async {
    final target = destination ?? state.point;
    if (target == null) {
      toast(context, '车辆暂无有效位置');
      return;
    }
    setState(() {
      routing = true;
      walking = walk;
    });
    try {
      final p = await state.amap.phoneLocation();
      final from = GeoPoint.fromGps(p.latitude, p.longitude);
      final result = await state.amap.route(
        from.lat,
        from.lon,
        target.lat,
        target.lon,
        walking: walk,
      );
      final points = <Json>[];
      for (final step in (result['steps'] as List?) ?? []) {
        for (final part in '${step['polyline'] ?? ''}'.split(';')) {
          final pair = part.split(',');
          if (pair.length == 2) {
            final a = double.tryParse(pair[1]), b = double.tryParse(pair[0]);
            if (a != null && b != null) {
              points.add({'lat': a, 'lon': b});
            }
          }
        }
      }
      if (!mounted) {
        return;
      }
      setState(() => route = result);
      await map.currentState?.command('showTrack', points);
    } catch (e) {
      if (mounted) {
        toast(context, '$e', success: false);
      }
    } finally {
      if (mounted) {
        setState(() => routing = false);
      }
    }
  }

  Future<void> navigation() async {
    final p = destination ?? state.point;
    if (p == null) {
      toast(context, '车辆暂无有效位置');
      return;
    }
    final type = await chooseNavApp(context);
    if (type == null) {
      return;
    }
    try {
      await state.amap.navigate(
        p.lat,
        p.lon,
        placeName ?? '我的星越 L',
        mode: type,
      );
    } catch (e) {
      if (mounted) {
        toast(context, '$e', success: false);
      }
    }
  }

  @override
  Widget build(BuildContext c) => StateView(
    state: state,
    builder: (c) => Stack(
      children: [
        Positioned.fill(
          child: AmapView(
            key: map,
            service: state.amap,
            point: state.point,
            // Toggles pressed before the map was ready, or before a retry.
            onReady: (_) {
              if (satellite) map.currentState?.command('satellite', true);
              map.currentState?.command('showTraffic', traffic);
            },
          ),
        ),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
            child: Column(
              children: [
                Row(
                  children: [
                    if (widget.standalone)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Glass(
                          radius: 22,
                          child: IconButton(
                            onPressed: () => Navigator.pop(c),
                            icon: const Icon(Icons.arrow_back_rounded),
                          ),
                        ),
                      ),
                    Expanded(
                      child: _raised(
                        c,
                        radius: 26,
                        child: TextField(
                          controller: search,
                          style: type(14, color: const Color(0xff20232b)),
                          cursorColor: const Color(0xff1677ff),
                          decoration: InputDecoration(
                            hintText: '搜索地点、道路、企业',
                            hintStyle: type(14, color: const Color(0xff777f8c)),
                            prefixIconColor: const Color(0xff626b78),
                            suffixIconColor: const Color(0xff626b78),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(26),
                              borderSide: BorderSide.none,
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(26),
                              borderSide: const BorderSide(
                                color: Color(0xff1677ff),
                              ),
                            ),
                            filled: true,
                            prefixIcon: const Icon(Icons.search_rounded),
                            fillColor: Colors.white,
                            suffixIcon: searching
                                ? const Padding(
                                    padding: EdgeInsets.all(16),
                                    child: SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  )
                                : search.text.isEmpty && destination == null
                                ? null
                                : IconButton(
                                    tooltip: '清空搜索',
                                    onPressed: () {
                                      search.clear();
                                      timer?.cancel();
                                      generation++;
                                      searching = false;
                                      setState(() {
                                        results = [];
                                        destination = null;
                                        placeName = null;
                                        route = null;
                                      });
                                      map.currentState?.command(
                                        'clearMap',
                                        null,
                                      );
                                    },
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                    ),
                                  ),
                          ),
                          onChanged: (s) {
                            setState(() {});
                            timer?.cancel();
                            timer = Timer(
                              const Duration(milliseconds: 350),
                              () => lookup(s),
                            );
                          },
                          onSubmitted: lookup,
                        ),
                      ),
                    ),
                  ],
                ),
                if (results.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: SoftCard(
                      padding: EdgeInsets.zero,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 240),
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: results.length,
                          itemBuilder: (c, i) {
                            final r = results[i];
                            return ListTile(
                              dense: true,
                              leading: const Icon(Icons.location_on_outlined),
                              title: Text(
                                '${r['name']}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                '${r['address'] is String ? r['address'] : r['adname'] ?? ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onTap: () {
                                final pair = (r['location'] as String).split(
                                  ',',
                                );
                                final p = GeoPoint(
                                  double.parse(pair[1]),
                                  double.parse(pair[0]),
                                );
                                FocusScope.of(c).unfocus();
                                timer?.cancel();
                                generation++;
                                searching = false;
                                setState(() {
                                  destination = p;
                                  placeName = '${r['name']}';
                                  results = [];
                                  route = null;
                                });
                                map.currentState?.command(
                                  'markPlace',
                                  p.json(),
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        // Make room for the keyboard and the search results.
        if (results.isEmpty && View.of(c).viewInsets.bottom == 0)
          Positioned(
            left: 16,
            right: 16,
            bottom: MediaQuery.paddingOf(c).bottom + 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [_tools(c), const SizedBox(height: 12), _card(c)],
            ),
          ),
      ],
    ),
  );

  Widget _tools(BuildContext c) {
    Widget line() => Container(
      width: 24,
      height: 1,
      color: Theme.of(c).colorScheme.outlineVariant,
    );
    return _raised(
      c,
      radius: 18,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _mapButton('切换卫星地图', Icons.layers_outlined, () {
            setState(() => satellite = !satellite);
            map.currentState?.command('satellite', satellite);
          }, on: satellite),
          line(),
          _mapButton('实时路况', Icons.traffic_outlined, () {
            setState(() => traffic = !traffic);
            map.currentState?.command('showTraffic', traffic);
          }, on: traffic),
          line(),
          _mapButton(
            '电子围栏',
            Icons.radar_rounded,
            () => pushPage(c, FenceListPage(state: state)),
          ),
          line(),
          _mapButton('手机位置', Icons.my_location_rounded, phone),
          line(),
          _mapButton('回到车辆', Icons.directions_car_outlined, () {
            setState(() {
              destination = null;
              placeName = null;
              route = null;
            });
            map.currentState?.command('clearMap', null);
            map.currentState?.command('centerCar', null);
          }),
        ],
      ),
    );
  }

  Widget _card(BuildContext c) {
    final colors = Theme.of(c).colorScheme;
    final meters = double.tryParse('${route?['distance']}') ?? 0;
    final minutes = ((double.tryParse('${route?['duration']}') ?? 0) / 60)
        .ceil();
    final distance = meters >= 1000
        ? '${(meters / 1000).toStringAsFixed(1)} 公里'
        : '${meters.round()} 米';
    return _raised(
      c,
      radius: 24,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => pushPage(c, LocationDetailPage(state: state)),
              child: Row(
                children: [
                  if (placeName == null)
                    SizedBox(
                      width: 84,
                      height: 46,
                      child: CarView(CarLook.of(state)),
                    )
                  else
                    const IconBadge(Icons.place_rounded, size: 46),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          placeName ??
                              (state.garage.preference('maskLocation')
                                  ? '位置已隐藏'
                                  : state.address),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: type(16, weight: FontWeight.w600),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          route != null
                              ? '${walking ? '步行' : '驾车'} $distance · 约 $minutes 分钟'
                              : placeName != null
                              ? '搜索的目的地'
                              : '车辆上报 ${state.updateTime}',
                          style: type(
                            13,
                            color: route != null
                                ? colors.primary
                                : colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    semanticLabel: '位置详情',
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _mode(c, '步行路线', Icons.directions_walk_rounded, true),
                const SizedBox(width: 8),
                _mode(c, '驾车路线', Icons.directions_car_outlined, false),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: routing || (destination ?? state.point) == null
                        ? null
                        : navigation,
                    icon: const Icon(Icons.navigation_rounded, size: 20),
                    label: const Text('导航过去'),
                  ),
                ),
              ],
            ),
            if (routing)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: LinearProgressIndicator(minHeight: 2),
              ),
          ],
        ),
      ),
    );
  }

  Widget _mode(BuildContext c, String tooltip, IconData icon, bool walk) {
    final colors = Theme.of(c).colorScheme;
    final on = route != null && walking == walk;
    return IconButton.filled(
      tooltip: tooltip,
      style: IconButton.styleFrom(
        backgroundColor: on ? AppColors.primary : colors.surfaceContainerHigh,
        foregroundColor: on ? Colors.white : colors.onSurface,
        fixedSize: const Size(52, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      onPressed: routing || (destination ?? state.point) == null
          ? null
          : () => plan(walk),
      icon: Icon(icon),
    );
  }

  Widget _raised(
    BuildContext c, {
    required double radius,
    required Widget child,
  }) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: .18),
          blurRadius: 20,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: Material(
      color: Theme.of(c).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(radius),
      clipBehavior: Clip.antiAlias,
      child: child,
    ),
  );

  Widget _mapButton(
    String tooltip,
    IconData icon,
    VoidCallback action, {
    bool on = false,
  }) => IconButton(
    tooltip: tooltip,
    onPressed: action,
    icon: Icon(
      icon,
      color: on
          ? Theme.of(context).colorScheme.primary
          : Theme.of(context).colorScheme.onSurface,
    ),
  );
}

class LocationDetailPage extends StatelessWidget {
  final AppState state;
  const LocationDetailPage({super.key, required this.state});
  @override
  Widget build(BuildContext c) => AppPage(
    title: '位置详情',
    child: StateView(
      state: state,
      builder: (c) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SizedBox(
            height: 250,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: AmapView(service: state.amap, point: state.point),
            ),
          ),
          const SizedBox(height: 16),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(state.address, style: type(20, weight: FontWeight.w500)),
                const SizedBox(height: 12),
                InfoRow('位置更新时间', state.updateTime),
                InfoRow(
                  '位置可信',
                  ['true', '1'].contains(
                        '${state.status['basic']?['position']?['posCanBeTrusted']}',
                      )
                      ? '车辆确认'
                      : '未确认',
                ),
                InfoRow(
                  '坐标',
                  state.garage.preference('maskLocation')
                      ? '已隐藏'
                      : state.point == null
                      ? '—'
                      : '${state.point!.lat.toStringAsFixed(6)}, ${state.point!.lon.toStringAsFixed(6)}',
                ),
                const SizedBox.shrink(),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: state.busy ? null : () => state.reload(),
            child: const Text('刷新位置'),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: state.address));
              if (c.mounted) {
                toast(c, '地址已复制', success: true);
              }
            },
            child: const Text('复制地址'),
          ),
        ],
      ),
    ),
  );
}
