import 'package:material_ui/material_ui.dart';
import '../api/geely_client.dart';
import '../models/fuel_ledger.dart';
import 'design.dart';
import 'kit.dart';

class LedgerCharts extends StatefulWidget {
  final List<Json> fuel, expenses;
  const LedgerCharts({super.key, required this.fuel, required this.expenses});
  @override
  State<LedgerCharts> createState() => _LedgerChartsState();
}

class _LedgerChartsState extends State<LedgerCharts> {
  int selected = 5;
  @override
  Widget build(BuildContext c) {
    final now = DateTime.now(),
        months = [
          for (var i = 5; i >= 0; i--)
            DateTime(DateTime.now().year, DateTime.now().month - i),
        ];
    final values = months
        .map(
          (month) => [...widget.fuel, ...widget.expenses]
              .where((r) {
                final d = fuelTime(r['time']);
                return d?.year == month.year && d?.month == month.month;
              })
              .fold(0.0, (v, r) => v + (fuelNumber(r['amount']) ?? 0)),
        )
        .toList();
    final intervals = FuelLedger.intervals(widget.fuel);
    final peak = intervals.fold(
      1.0,
      (a, r) =>
          (r['lPer100'] as num) > a ? (r['lPer100'] as num).toDouble() : a,
    );
    return Column(
      children: [
        SoftCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('支出趋势', style: type(17, weight: FontWeight.w500)),
                  const Spacer(),
                  Text('近6个月', style: type(11, color: mutedOf(c))),
                ],
              ),
              const SizedBox(height: 10),
              Figure(
                money(values[selected]),
                '${months[selected].month}月',
                size: 26,
              ),
              const SizedBox(height: 18),
              Bars(
                values: values,
                labels: [for (final m in months) '${m.month}月'],
                selected: selected,
                onSelect: (i) => setState(() => selected = i),
                semantic: (i) =>
                    '${months[i].month}月支出${values[i].toStringAsFixed(2)}元',
              ),
            ],
          ),
        ),
        if (widget.expenses.isNotEmpty) ...[
          const SizedBox(height: 12),
          _breakdown(c),
        ],
        const SizedBox(height: 12),
        SoftCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('加满区间油耗', style: type(17, weight: FontWeight.w500)),
              const SizedBox(height: 14),
              if (intervals.isEmpty)
                Text(
                  '记录两次加满后，显示实测油耗与百公里油费。',
                  style: type(12, color: mutedOf(c)),
                ),
              for (final interval in intervals.reversed.take(5))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${(fuelTime(interval['end']) ?? now).month}/${(fuelTime(interval['end']) ?? now).day}',
                              style: type(11, color: mutedOf(c)),
                            ),
                          ),
                          Text(
                            '${(interval['lPer100'] as num).toStringAsFixed(1)} L/100km',
                            style: type(15, weight: FontWeight.w500),
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      LinearProgressIndicator(
                        value: ((interval['lPer100'] as num) / peak)
                            .clamp(0, 1)
                            .toDouble(),
                        minHeight: 5,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${(interval['distance'] as num).toStringAsFixed(0)} km · ¥${(interval['costPer100'] as num).toStringAsFixed(1)}/百公里',
                        style: type(10, color: mutedOf(c)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _breakdown(BuildContext c) {
    final sums = <String, double>{};
    for (final r in [...widget.fuel, ...widget.expenses]) {
      final k = '${r['category'] ?? '加油'}';
      sums[k] = (sums[k] ?? 0) + (fuelNumber(r['amount']) ?? 0);
    }
    final rows = sums.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = rows.fold(0.0, (a, e) => a + e.value);
    if (total <= 0) return const SizedBox();
    // Largest remainder, so the shares add up to 100.
    final exact = [for (final e in rows) e.value / total * 100];
    final share = [for (final x in exact) x.floor()];
    final order = [for (var i = 0; i < rows.length; i++) i]
      ..sort((a, b) => (exact[b] % 1).compareTo(exact[a] % 1));
    for (
      var i = 0, left = 100 - share.fold(0, (a, b) => a + b);
      i < left;
      i++
    ) {
      share[order[i % order.length]]++;
    }
    const palette = [
      Color(0xff3d8bff),
      Color(0xff3fd6a0),
      Color(0xffffb35c),
      Color(0xffff7a6b),
      Color(0xffa678ff),
      Color(0xff5ccbe8),
      Color(0xff8a92a3),
    ];
    return SoftCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('支出构成', style: type(17, weight: FontWeight.w500)),
          const SizedBox(height: 18),
          Row(
            children: [
              SizedBox.square(
                dimension: 112,
                child: CustomPaint(
                  painter: _Donut([
                    for (final (i, e) in rows.indexed)
                      (e.value / total, palette[i % palette.length]),
                  ]),
                ),
              ),
              const SizedBox(width: 22),
              Expanded(
                child: Column(
                  children: [
                    for (final (i, e) in rows.indexed)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                color: palette[i % palette.length],
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(child: Text(e.key, style: type(14))),
                            Text(
                              '${share[i]}%',
                              style: type(14, weight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Donut extends CustomPainter {
  final List<(double, Color)> parts;
  _Donut(this.parts);
  @override
  void paint(Canvas c, Size s) {
    final rect = (Offset.zero & s).deflate(10);
    var at = -1.5708;
    for (final (share, color) in parts) {
      final sweep = share * 6.28319;
      final gap = parts.length > 1 ? .05 : 0.0;
      c.drawArc(
        rect,
        at + gap / 2,
        sweep - gap > .02 ? sweep - gap : .02,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 18
          ..color = color,
      );
      at += sweep;
    }
  }

  @override
  bool shouldRepaint(_Donut old) => old.parts != parts;
}

IconData expenseIcon(String category) => switch (category) {
  '加油' => Icons.local_gas_station_outlined,
  '停车' => Icons.local_parking_rounded,
  '保险' => Icons.shield_outlined,
  '保养' => Icons.build_outlined,
  '维修' => Icons.car_repair_outlined,
  '过路费' => Icons.toll_outlined,
  _ => Icons.receipt_long_outlined,
};
