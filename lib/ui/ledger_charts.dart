import 'package:material_ui/material_ui.dart';
import '../api/geely_client.dart';
import '../models/fuel_ledger.dart';
import 'design.dart';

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
    final max = values.reduce((a, b) => a > b ? a : b);
    final intervals = FuelLedger.intervals(widget.fuel);
    final peak = intervals.fold(
      1.0,
      (a, r) =>
          (r['lPer100'] as num) > a ? (r['lPer100'] as num).toDouble() : a,
    );
    return Column(
      children: [
        SoftCard(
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
              const SizedBox(height: 12),
              Text(
                '${months[selected].year}年${months[selected].month}月 · ¥${values[selected].toStringAsFixed(2)}',
                style: type(13, color: mutedOf(c)),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 142,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < 6; i++)
                      Expanded(
                        child: Semantics(
                          button: true,
                          label:
                              '${months[i].month}月支出${values[i].toStringAsFixed(2)}元',
                          child: InkWell(
                            onTap: () => setState(() => selected = i),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      values[i] == 0
                                          ? '0'
                                          : values[i].toStringAsFixed(0),
                                      style: type(9, color: mutedOf(c)),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Container(
                                    height: max == 0
                                        ? 3
                                        : 3 + values[i] / max * 90,
                                    decoration: BoxDecoration(
                                      color: Theme.of(c).colorScheme.primary
                                          .withValues(
                                            alpha: selected == i ? 1 : .3,
                                          ),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '${months[i].month}月',
                                    style: type(10, color: mutedOf(c)),
                                  ),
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
        const SizedBox(height: 14),
        SoftCard(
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
}
