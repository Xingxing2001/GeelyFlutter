import 'dart:convert';
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../api/geely_client.dart';
import '../models/app_state.dart';
import '../models/driving_log.dart';
import '../api/features.dart';
import 'amap_view.dart';
import 'components.dart';
import 'design.dart';

class TripsPage extends StatefulWidget {
  final AppState state;
  const TripsPage({super.key, required this.state});
  @override
  State<TripsPage> createState() => _TripsState();
}

class _TripsState extends State<TripsPage> {
  DateTime? selected;
  String range = '全部时间';
  bool loading = false, more = false;
  int page = 1, request = 0;
  String? error;
  List<Json> cloud = [];
  String vin = '';
  @override
  void initState() {
    super.initState();
    vin = widget.state.vin;
    widget.state.addListener(changed);
    load();
  }

  @override
  void dispose() {
    request++;
    widget.state.removeListener(changed);
    super.dispose();
  }

  void changed() {
    if (mounted && vin != widget.state.vin) {
      vin = widget.state.vin;
      cloud = [];
      load();
    }
  }

  DateTime? get from {
    final now = DateTime.now();
    if (selected != null) {
      return DateTime(selected!.year, selected!.month, selected!.day);
    }
    return range == '近7天'
        ? now.subtract(const Duration(days: 7))
        : range == '本月'
        ? DateTime(now.year, now.month)
        : null;
  }

  Future<void> load({bool next = false}) async {
    final state = widget.state, car = widget.state.selected;
    if (car == null || !state.loggedIn) return;
    final id = ++request, key = state.garage.accountKey, target = car['vin'];
    setState(() {
      loading = true;
      error = null;
      if (!next) {
        page = 1;
        cloud = [];
      }
    });
    try {
      final raw = await state.client.drivingLogs(
        car,
        page: next ? page + 1 : 1,
        from: from,
        until: selected == null ? null : from!.add(const Duration(days: 1)),
      );
      if (!mounted ||
          id != request ||
          !state.loggedIn ||
          key != state.garage.accountKey ||
          target != state.vin) {
        return;
      }
      final rows = objectList(raw).map(normalizeDrivingLog).toList();
      setState(() {
        cloud = next ? [...cloud, ...rows] : rows;
        if (next) page++;
        more = rows.length >= 20;
      });
      resolveAddresses(rows, id, key, target);
    } catch (e) {
      if (mounted && id == request) setState(() => error = '$e');
    } finally {
      if (mounted && id == request) setState(() => loading = false);
    }
  }

  Future<void> resolveAddresses(
    List<Json> rows,
    int id,
    String? scope,
    dynamic carVin,
  ) async {
    for (final row in rows) {
      if (!mounted ||
          request != id ||
          !widget.state.loggedIn ||
          widget.state.vin != carVin ||
          widget.state.garage.accountKey != scope) {
        return;
      }
      final names = await drivingAddresses(widget.state.amap, row);
      if (!mounted ||
          request != id ||
          !widget.state.loggedIn ||
          widget.state.vin != carVin ||
          widget.state.garage.accountKey != scope) {
        return;
      }
      if (names.isNotEmpty) setState(() => row.addAll(names));
    }
  }

  @override
  Widget build(BuildContext c) => StateView(
    state: widget.state,
    builder: (c) {
      final all = cloud;
      final rows = all.where((r) {
        final at = logTime(r['start']);
        return from == null ||
            (at != null &&
                !at.isBefore(from!) &&
                (selected == null ||
                    at.isBefore(from!.add(const Duration(days: 1)))));
      }).toList()..sort((a, b) => '${b['start']}'.compareTo('${a['start']}'));
      final km = rows.fold(0.0, (a, r) => a + (logNumber(r['distance']) ?? 0));
      final secs = rows.fold(
        0.0,
        (a, r) => a + (logNumber(r['duration']) ?? 0),
      );
      final today = DateTime.now();
      final week = [
        for (var i = 6; i >= 0; i--)
          DateTime(today.year, today.month, today.day - i),
      ];
      double on(DateTime d) => rows.fold(0.0, (a, r) {
        final t = logTime(r['start']);
        return t != null &&
                t.year == d.year &&
                t.month == d.month &&
                t.day == d.day
            ? a + (logNumber(r['distance']) ?? 0)
            : a;
      });
      final days = week.map(on).toList();
      return RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            20,
            MediaQuery.paddingOf(c).top + 18,
            20,
            120,
          ),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('行程', style: type(30, weight: FontWeight.w600)),
                ),
                if (selected != null)
                  ActionChip(
                    label: Text('${selected!.month}月${selected!.day}日'),
                    avatar: const Icon(Icons.close_rounded, size: 16),
                    tooltip: '清除日期',
                    onPressed: () {
                      setState(() => selected = null);
                      load();
                    },
                  ),
                IconButton(
                  tooltip: '按日期筛选',
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: c,
                      initialDate: selected ?? DateTime.now(),
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (d != null && mounted) {
                      setState(() => selected = d);
                      load();
                    }
                  },
                  icon: const Icon(Icons.calendar_month_outlined),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Segmented<String>(
              options: const {'全部时间': '全部', '近7天': '近7天', '本月': '本月'},
              value: selected == null ? range : null,
              onChanged: (v) {
                setState(() {
                  range = v;
                  selected = null;
                });
                load();
              },
            ),
            const SizedBox(height: 14),
            if (rows.isNotEmpty)
              SoftCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      more ? '已加载行程合计' : '行程合计',
                      style: type(13, color: mutedOf(c)),
                    ),
                    const SizedBox(height: 8),
                    Figure(
                      km.toStringAsFixed(1),
                      '公里',
                      size: 46,
                      weight: FontWeight.w300,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${rows.length} 次出行 · ${logDurationShort(secs)}',
                      style: type(14, color: mutedOf(c)),
                    ),
                    if (days.any((d) => d > 0)) ...[
                      const SizedBox(height: 22),
                      Bars(
                        height: 64,
                        values: days,
                        labels: [
                          for (final d in week)
                            d == week.last
                                ? '今天'
                                : '周${'一二三四五六日'[d.weekday - 1]}',
                        ],
                        semantic: (i) =>
                            '${week[i].month}月${week[i].day}日 ${days[i].toStringAsFixed(1)}公里',
                      ),
                    ],
                  ],
                ),
              ),
            if (error != null)
              EmptyView('行程暂未同步', error!, onRetry: load, button: '重新加载'),
            if (loading && rows.isEmpty)
              const Padding(
                padding: EdgeInsets.all(60),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              ),
            if (!loading && error == null && rows.isEmpty)
              EmptyView(
                '暂无行程',
                selected == null ? '新的行程会自动显示在这里' : '这一天没有行程',
                icon: Icons.route_outlined,
              ),
            for (var i = 0; i < rows.length; i++) ...[
              if (i == 0 ||
                  '${rows[i]['start']}'.split('T').first !=
                      '${rows[i - 1]['start']}'.split('T').first)
                SectionTitle(
                  logTime(rows[i]['start']) == null
                      ? '时间待同步'
                      : '${logTime(rows[i]['start'])!.month}月${logTime(rows[i]['start'])!.day}日',
                  detail: logTime(rows[i]['start']) == null
                      ? null
                      : '${on(logTime(rows[i]['start'])!).toStringAsFixed(1)} 公里',
                ),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _LogCard(
                  trip: rows[i],
                  onTap: () => pushPage(
                    c,
                    TripDetailPage(
                      state: widget.state,
                      trip: {...rows[i], 'cloud': true},
                    ),
                  ),
                ),
              ),
            ],
            if (more && error == null)
              Center(
                child: TextButton(
                  onPressed: loading ? null : () => load(next: true),
                  child: Text(loading ? '加载中…' : '加载更多'),
                ),
              ),
          ],
        ),
      );
    },
  );
}

String _clock(dynamic t) => displayTime(t).split(' ').last;

/// Start and end joined by a line.
class _Route extends StatelessWidget {
  final Json trip;
  const _Route(this.trip);
  @override
  Widget build(BuildContext c) {
    final colors = Theme.of(c).colorScheme;
    Widget stop(String key, String time, bool end) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 22,
            child: CustomPaint(
              painter: _StopPainter(
                end ? const Color(0xffff8a4c) : const Color(0xff3fd6a0),
                colors.outlineVariant,
                end,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: end ? 0 : 18),
              child: Text(
                '${trip[key] ?? '—'}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: type(15, weight: FontWeight.w500),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(_clock(trip[time]), style: type(13, color: mutedOf(c))),
        ],
      ),
    );
    return Column(
      children: [
        stop('startName', 'start', false),
        stop('endName', 'end', true),
      ],
    );
  }
}

class _StopPainter extends CustomPainter {
  final Color dot, line;
  final bool end;
  _StopPainter(this.dot, this.line, this.end);
  @override
  void paint(Canvas c, Size s) {
    final o = Offset(s.width / 2, 9);
    if (!end) {
      c.drawLine(
        o,
        Offset(o.dx, s.height + 9),
        Paint()
          ..color = line
          ..strokeWidth = 2,
      );
    }
    c.drawCircle(o, 8, Paint()..color = dot.withValues(alpha: .25));
    c.drawCircle(o, 4.5, Paint()..color = dot);
  }

  @override
  bool shouldRepaint(_StopPainter o) =>
      o.dot != dot || o.line != line || o.end != end;
}

class _LogCard extends StatelessWidget {
  final Json trip;
  final VoidCallback onTap;
  const _LogCard({required this.trip, required this.onTap});
  @override
  Widget build(BuildContext c) => PressScale(
    child: SoftCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              _Route(trip),
              const SizedBox(height: 18),
              Row(
                children: [
                  for (final (label, value, unit) in [
                    ('里程', logMetric(trip['distance']), 'km'),
                    ('时长', logDurationShort(trip['duration']), ''),
                    ('油耗', logMetric(trip['fuelConsumption']), 'L/100km'),
                  ])
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Figure(value, unit, size: 19),
                          const SizedBox(height: 4),
                          Text(label, style: type(12, color: mutedOf(c))),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class TripDetailPage extends StatefulWidget {
  final AppState state;
  final Json trip;
  const TripDetailPage({super.key, required this.state, required this.trip});
  @override
  State<TripDetailPage> createState() => _TripDetailState();
}

class _TripDetailState extends State<TripDetailPage> {
  List<Json> points = [];
  bool loading = false;
  String? error;
  late final String ownerVin;
  late final String? ownerScope;
  bool get valid =>
      state.loggedIn &&
      state.vin == ownerVin &&
      state.garage.accountKey == ownerScope;
  late Json record;
  Json get trip => record;
  AppState get state => widget.state;
  @override
  void initState() {
    super.initState();
    record = Map<String, dynamic>.from(widget.trip);
    ownerVin = state.vin;
    ownerScope = state.garage.accountKey;
    points = trip['cloud'] == true
        ? []
        : normalizeLogPoints(trip['points'] ?? []);
    resolveNames();
    if (trip['cloud'] == true) load();
  }

  Future<void> resolveNames() async {
    final names = await drivingAddresses(state.amap, trip);
    if (mounted && valid && names.isNotEmpty) {
      setState(() => record.addAll(names));
    }
  }

  Future<void> load() async {
    final car = state.selected, scope = state.garage.accountKey;
    if (!valid ||
        car == null ||
        trip['id'] == null ||
        trip['start'] == null ||
        trip['end'] == null) {
      setState(() => error = '此行程暂无轨迹信息');
      return;
    }
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final raw = await state.client.drivingTrack(car, trip);
      if (mounted &&
          valid &&
          state.loggedIn &&
          scope == state.garage.accountKey &&
          car['vin'] == state.vin) {
        setState(() => points = normalizeLogPoints(raw));
      }
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext c) => StateView(
    state: state,
    builder: (c) => valid
        ? page(c)
        : const AppPage(title: '日志详情', child: EmptyView('车辆已切换', '请返回重新选择行程')),
  );
  Widget page(BuildContext c) => AppPage(
    title: '日志详情',
    actions: [
      IconButton(
        tooltip: '导出行程',
        onPressed: () => export(c),
        icon: const Icon(Icons.ios_share_outlined),
      ),
    ],
    child: ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      children: [
        SizedBox(
          height: (MediaQuery.sizeOf(c).height * .42).clamp(260.0, 420.0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: points.length < 2
                ? ColoredBox(
                    color: Theme.of(c).colorScheme.surfaceContainerLow,
                    child: Center(
                      child: loading
                          ? const CircularProgressIndicator(strokeWidth: 2)
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.route_outlined, size: 36),
                                const SizedBox(height: 10),
                                Text(error ?? '暂无可展示的轨迹'),
                                if (error != null && trip['cloud'] == true)
                                  TextButton(
                                    onPressed: load,
                                    child: const Text('重试'),
                                  ),
                              ],
                            ),
                    ),
                  )
                : AmapView(
                    key: ValueKey(points),
                    service: state.amap,
                    onReady: (controller) => controller.runJavaScript(
                      'showTrack(${jsonEncode(points)});',
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 16),
        SoftCard(padding: const EdgeInsets.all(18), child: _Route(trip)),
        const SizedBox(height: 10),
        ReadingGrid([
          Reading(
            Icons.route_outlined,
            '行驶距离',
            logMetric(trip['distance']),
            'km',
          ),
          Reading(
            Icons.schedule_outlined,
            '行驶时间',
            logDurationShort(trip['duration']),
          ),
          Reading(
            Icons.speed_outlined,
            '平均速度',
            logMetric(trip['avgSpeed']),
            'km/h',
          ),
          Reading(
            Icons.local_gas_station_outlined,
            '平均油耗',
            logMetric(trip['fuelConsumption']),
            'L/100km',
          ),
          if (points.any((p) => p['speed'] != null))
            Reading(
              Icons.north_east_rounded,
              '最高采样速度',
              points
                  .map((p) => logNumber(p['speed']) ?? 0)
                  .reduce((a, b) => a > b ? a : b)
                  .toStringAsFixed(1),
              'km/h',
            ),
        ]),
        if (points.where((p) => p['speed'] != null).length >= 2) ...[
          const SizedBox(height: 16),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('速度变化', style: type(16, weight: FontWeight.w500)),
                    const Spacer(),
                    Text('km/h', style: type(11, color: mutedOf(c))),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 100,
                  child: Row(
                    children: [
                      SizedBox(
                        width: 28,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              points
                                  .map((p) => logNumber(p['speed']) ?? 0)
                                  .reduce((a, b) => a > b ? a : b)
                                  .toStringAsFixed(0),
                              style: type(10, color: mutedOf(c)),
                            ),
                            Text('0', style: type(10, color: mutedOf(c))),
                          ],
                        ),
                      ),
                      Expanded(
                        child: CustomPaint(
                          size: const Size(double.infinity, 100),
                          painter: _SpeedPainter(
                            points,
                            Theme.of(c).colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(left: 28),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        displayTime(points.first['time']).split(' ').last,
                        style: type(10, color: mutedOf(c)),
                      ),
                      Text(
                        displayTime(points.last['time']).split(' ').last,
                        style: type(10, color: mutedOf(c)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        if (trip['cloud'] != true) ...[
          const SizedBox(height: 20),
          OutlinedButton(
            onPressed: () async {
              if (await confirm(
                c,
                '删除行程记录？',
                '删除后无法恢复。',
                action: '删除',
                danger: true,
              )) {
                await state.garage.remove('trips', '${trip['id']}');
                if (c.mounted) Navigator.pop(c);
              }
            },
            child: const Text('删除本机记录'),
          ),
        ],
      ],
    ),
  );
  Future<void> export(BuildContext c) async {
    if (!valid) {
      toast(c, '车辆或账号已变更，请重新打开日志');
      return;
    }
    try {
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/xingyue-trip-${DateTime.now().millisecondsSinceEpoch}.json',
      );
      await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert({...trip, 'points': points}),
      );
      if (!c.mounted || !valid) return;
      final box = c.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: '行车日志',
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (_) {
      if (c.mounted) toast(c, '导出失败，请重试', success: false);
    }
  }
}

class _SpeedPainter extends CustomPainter {
  final List<Json> points;
  final Color color;
  _SpeedPainter(this.points, this.color);
  @override
  void paint(Canvas c, Size s) {
    final rows = points.where((p) => logNumber(p['speed']) != null).toList();
    if (rows.length < 2) return;
    final max = rows
        .map((p) => logNumber(p['speed'])!)
        .reduce((a, b) => a > b ? a : b);
    final path = Path();
    final firstTime = logTime(rows.first['time']),
        lastTime = logTime(rows.last['time']);
    final total = firstTime != null && lastTime != null
        ? lastTime.difference(firstTime).inMilliseconds
        : 0;
    for (var i = 0; i < rows.length; i++) {
      final at = logTime(rows[i]['time']);
      final fraction = total > 0 && at != null
          ? at.difference(firstTime!).inMilliseconds / total
          : i / (rows.length - 1);
      final x = fraction * s.width,
          y =
              s.height -
              (max == 0
                  ? 0
                  : logNumber(rows[i]['speed'])! / max * (s.height - 8));
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final area = Path.from(path)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    c.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: .38), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & s),
    );
    c.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 2.4,
    );
  }

  @override
  bool shouldRepaint(_SpeedPainter old) =>
      old.points != points || old.color != color;
}
