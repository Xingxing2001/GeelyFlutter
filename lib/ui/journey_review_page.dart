import 'package:material_ui/material_ui.dart';
import '../api/geely_client.dart';
import '../api/features.dart';
import '../models/app_state.dart';
import '../models/driving_log.dart';
import 'components.dart';
import 'design.dart';
import 'car_view.dart';
import 'trip_pages.dart';

class JourneyReviewPage extends StatefulWidget {
  final AppState state;
  const JourneyReviewPage({super.key, required this.state});
  @override
  State<JourneyReviewPage> createState() => _JourneyState();
}

class _JourneyState extends State<JourneyReviewPage> {
  List<Json> rows = [];
  bool loading = false, more = false;
  int page = 0, days = 30, request = 0;
  String? error;
  late String vin;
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
      request++;
      setState(() {
        rows = [];
        error = null;
        more = false;
        loading = false;
        page = 0;
      });
      load();
    }
  }

  Future<void> load({bool next = false}) async {
    final s = widget.state,
        car = widget.state.selected,
        scope = widget.state.garage.accountKey;
    if (car == null || !s.loggedIn) return;
    final id = ++request,
        now = DateTime.now(),
        from = DateTime.now().subtract(Duration(days: days));
    setState(() {
      loading = true;
      error = null;
      if (!next) {
        rows = [];
        page = 0;
      }
    });
    try {
      var accumulated = List<Json>.from(rows), current = page;
      for (var i = 0; i < 5; i++) {
        final result = await s.client.drivingLogs(
          car,
          page: current + 1,
          from: from,
          until: now,
        );
        if (!mounted ||
            request != id ||
            !s.loggedIn ||
            s.vin != car['vin'] ||
            s.garage.accountKey != scope) {
          return;
        }
        final raw = objectList(result),
            batch = raw.map(normalizeDrivingLog).where((r) {
              final start = logTime(r['start']);
              return start != null &&
                  !start.isBefore(from) &&
                  !start.isAfter(now);
            }).toList();
        final known = accumulated.map((r) => '${r['id']}').toSet();
        accumulated.addAll(batch.where((r) => known.add('${r['id']}')));
        current++;
        more = raw.length >= 20;
        if (!more) break;
      }
      setState(() {
        rows = accumulated
          ..sort((a, b) => '${b['start']}'.compareTo('${a['start']}'));
        page = current;
      });
    } catch (e) {
      if (mounted && request == id) setState(() => error = '$e');
    } finally {
      if (mounted && request == id) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final groups = <String, List<Json>>{};
    for (final r in rows) {
      final d = logTime(r['start']);
      if (d != null) {
        (groups['${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}'] ??=
                [])
            .add(r);
      }
    }
    final distance = rows.fold(
      0.0,
      (a, r) => a + (logNumber(r['distance']) ?? 0),
    );
    return AppPage(
      title: '旅程回顾',
      actions: [
        PopupMenuButton<int>(
          tooltip: '选择回顾范围',
          initialValue: days,
          onSelected: (v) {
            setState(() => days = v);
            load();
          },
          itemBuilder: (_) => [
            for (final v in [7, 30, 90])
              PopupMenuItem(value: v, child: Text('近$v天')),
          ],
        ),
      ],
      child: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            SizedBox(
              height: 225,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 5,
                    child: Text(
                      '近$days天，与爱车同行',
                      style: type(14, color: mutedOf(c)),
                    ),
                  ),
                  Positioned(
                    right: -25,
                    left: 90,
                    top: 45,
                    height: 160,
                    child: CarView(CarLook.of(widget.state)),
                  ),
                  Positioned(
                    left: 0,
                    top: 55,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${groups.length} 天',
                          style: type(32, weight: FontWeight.w500),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '${distance.toStringAsFixed(1)} km',
                          style: type(26, weight: FontWeight.w500),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '已同步 ${rows.length} 次行程',
                          style: type(11, color: mutedOf(c)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (loading && rows.isEmpty)
              const Padding(
                padding: EdgeInsets.all(30),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              ),
            if (error != null) EmptyView('旅程暂未同步', error!, onRetry: load),
            if (!loading && rows.isEmpty && error == null)
              const EmptyView('这段时间还没有行程', '换个时间范围看看'),
            for (final e in groups.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: SoftCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.key, style: type(14, color: mutedOf(c))),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 24,
                        runSpacing: 8,
                        children: [
                          Text(
                            '${e.value.fold(0.0, (a, r) => a + (logNumber(r['distance']) ?? 0)).toStringAsFixed(1)} km',
                            style: type(23, weight: FontWeight.w500),
                          ),
                          Text(
                            logDurationShort(
                              e.value.fold(
                                0.0,
                                (a, r) => a + (logNumber(r['duration']) ?? 0),
                              ),
                            ),
                            style: type(20),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 18,
                        width: double.infinity,
                        child: CustomPaint(
                          painter: DayTimeline(
                            e.value,
                            Theme.of(c).colorScheme.primary,
                            Theme.of(c).colorScheme.surfaceContainerHigh,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('00:00', style: type(9, color: mutedOf(c))),
                          Text('24:00', style: type(9, color: mutedOf(c))),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text('蓝色为行程时段', style: type(10, color: mutedOf(c))),
                      for (final r in e.value) ...[
                        const Divider(height: 32),
                        InkWell(
                          onTap: () => pushPage(
                            c,
                            TripDetailPage(
                              state: widget.state,
                              trip: {...r, 'cloud': true},
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        displayTime(r['start']).split(' ').last,
                                        style: type(12, color: mutedOf(c)),
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        '${logMetric(r['distance'])} km · ${logDurationShort(r['duration'])}',
                                        style: type(
                                          18,
                                          weight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 7),
                                      Text(
                                        '${logMetric(r['fuelConsumption'])} L/100km',
                                        style: type(11, color: mutedOf(c)),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.chevron_right, size: 22),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            if (more)
              TextButton(
                onPressed: loading ? null : () => load(next: true),
                child: Text(loading ? '正在同步…' : '加载更多行程'),
              ),
          ],
        ),
      ),
    );
  }
}

class DayTimeline extends CustomPainter {
  final List<Json> trips;
  final Color active, track;
  DayTimeline(this.trips, this.active, this.track);
  @override
  void paint(Canvas c, Size s) {
    c.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(4)),
      Paint()..color = track,
    );
    for (final trip in trips) {
      final start = logTime(trip['start']), end = logTime(trip['end']);
      if (start == null || end == null || end.isBefore(start)) continue;
      final day = DateTime(start.year, start.month, start.day),
          a = start.difference(day).inSeconds / 86400,
          b = end.difference(day).inSeconds / 86400;
      final left = a.clamp(0, 1) * s.width, right = b.clamp(0, 1) * s.width;
      c.drawRect(
        Rect.fromLTRB(left, 0, right, s.height),
        Paint()..color = active,
      );
    }
  }

  @override
  bool shouldRepaint(DayTimeline old) =>
      old.trips != trips || old.active != active || old.track != track;
}
