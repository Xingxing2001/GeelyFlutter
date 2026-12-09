import 'package:material_ui/material_ui.dart';
import '../api/geely_client.dart';
import '../api/features.dart';
import '../models/app_state.dart';
import '../models/driving_log.dart';
import 'components.dart';
import 'design.dart';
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
      resolve(id);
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
    return AppPage(
      title: '旅程回顾',
      actions: [
        PopupMenuButton<int>(
          tooltip: '选择时间范围',
          initialValue: days,
          icon: const Icon(Icons.tune_rounded),
          onSelected: (v) {
            setState(() => days = v);
            load();
          },
          itemBuilder: (_) => [
            for (final v in [7, 30, 90])
              PopupMenuItem(value: v, child: Text('近 $v 天')),
          ],
        ),
      ],
      child: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          children: [
            if (loading && rows.isEmpty)
              const Padding(
                padding: EdgeInsets.all(60),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              ),
            if (error != null) EmptyView('旅程暂未同步', error!, onRetry: load),
            if (!loading && rows.isEmpty && error == null)
              const EmptyView(
                '这段时间还没有行程',
                '换个时间范围看看',
                icon: Icons.route_outlined,
              ),
            for (final e in groups.entries) ...[
              Padding(
                padding: const EdgeInsets.only(top: 18, bottom: 8),
                child: Text(_day(e.key), style: type(14, color: mutedOf(c))),
              ),
              SoftCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    for (final r in e.value)
                      InkWell(
                        onTap: () => pushPage(
                          c,
                          TripDetailPage(
                            state: widget.state,
                            trip: {...r, 'cloud': true},
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 15,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _place(r),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: type(15, weight: FontWeight.w500),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      displayTime(r['start']).split(' ').last,
                                      style: type(12, color: mutedOf(c)),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                '${logMetric(r['distance'])} km',
                                style: type(15),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 20,
                                color: mutedOf(c),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            if (more)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: TextButton(
                  onPressed: loading ? null : () => load(next: true),
                  child: Text(loading ? '正在同步…' : '加载更多'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _day(String key) {
    final d = DateTime.parse(key), now = DateTime.now();
    final ago = DateTime(now.year, now.month, now.day).difference(d).inDays;
    return ago == 0
        ? '今天'
        : ago == 1
        ? '昨天'
        : '${d.month}月${d.day}日 周${'一二三四五六日'[d.weekday - 1]}';
  }

  String _place(Json r) {
    if (widget.state.garage.preference('maskLocation')) return '行程';
    bool known(dynamic v) => v != null && !'$v'.contains('未提供');
    return known(r['endName'])
        ? '前往 ${r['endName']}'
        : known(r['startName'])
        ? '从 ${r['startName']} 出发'
        : '行程';
  }

  /// Names arrive one by one; stop as soon as the list changes.
  Future<void> resolve(int id) async {
    final scope = widget.state.garage.accountKey, carVin = widget.state.vin;
    bool current() =>
        mounted &&
        request == id &&
        widget.state.loggedIn &&
        widget.state.vin == carVin &&
        widget.state.garage.accountKey == scope;
    if (widget.state.garage.preference('maskLocation')) return;
    for (final r in rows.take(30).toList()) {
      if (!current()) return;
      final names = await drivingAddresses(widget.state.amap, r);
      if (!current()) return;
      if (names.isNotEmpty) setState(() => r.addAll(names));
    }
  }
}
