import 'package:material_ui/material_ui.dart';
import '../models/app_state.dart';
import '../models/fuel_ledger.dart';
import 'components.dart';
import 'control_pages.dart';
import 'design.dart';
import 'journey_review_page.dart';
import 'ownership_pages.dart';
import 'record_pages.dart';
import 'vehicle_pages.dart';

class OwnerHub extends StatelessWidget {
  final AppState state;
  const OwnerHub({super.key, required this.state});
  @override
  Widget build(BuildContext c) => StateView(
    state: state,
    builder: (c) {
      final fuel = state.garage.records('fuelLogs', state.vin);
      final other = state.garage.records('expenses', state.vin);
      final stats = FuelLedger.summary(fuel, other);
      final now = DateTime.now();
      final month = [...fuel, ...other]
          .where((r) {
            final d = fuelTime(r['time']);
            return d?.year == now.year && d?.month == now.month;
          })
          .fold(0.0, (a, r) => a + (fuelNumber(r['amount']) ?? 0));
      String n(dynamic v) => v is num ? v.toStringAsFixed(1) : '—';
      return ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          MediaQuery.paddingOf(c).top + 18,
          20,
          120,
        ),
        children: [
          Text('用车', style: type(30, weight: FontWeight.w600)),
          const SizedBox(height: 20),
          PressScale(
            child: SoftCard(
              padding: EdgeInsets.zero,
              child: InkWell(
                onTap: () => pushPage(c, RecordsPage(state: state)),
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${now.month}月支出',
                              style: type(14, color: mutedOf(c)),
                            ),
                          ),
                          Text('账本', style: type(14, color: mutedOf(c))),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: mutedOf(c),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Figure(
                        money(month),
                        '',
                        size: 46,
                        weight: FontWeight.w300,
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          for (final (v, u, l) in [
                            (money(stats['totalAmount'] as num, 0), '', '累计支出'),
                            (n(stats['lPer100']), 'L/100km', '实测油耗'),
                            (n(stats['costPer100']), '元', '百公里油费'),
                          ])
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Figure(v, v == '—' ? '' : u, size: 19),
                                  const SizedBox(height: 5),
                                  Text(l, style: type(12, color: mutedOf(c))),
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
          ),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _tile(
                    c,
                    Icons.local_gas_station_outlined,
                    '加油记录',
                    fuel.isEmpty ? '记录真实油耗' : '共 ${fuel.length} 次',
                    RecordsPage(state: state, fuel: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _tile(
                    c,
                    Icons.route_outlined,
                    '旅程回顾',
                    '里程与出行时段',
                    JourneyReviewPage(state: state),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _tile(
                    c,
                    Icons.monitor_heart_outlined,
                    '车辆健康',
                    '胎压、电瓶与保养',
                    HealthPage(state: state),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _tile(c, Icons.build_outlined, '保养提醒', switch (state
                      .value('additionalMaintenanceStatus', 'daysToService')) {
                    '—' => '设置提醒条件',
                    final d => '距保养 $d 天',
                  }, MaintenanceReminderPage(state: state)),
                ),
              ],
            ),
          ),
          const SectionTitle('更多'),
          MenuGroup([
            MenuItem(
              Icons.directions_car_outlined,
              '车辆资料',
              () => pushPage(c, VehicleDetailsPage(state: state)),
            ),
            MenuItem(
              Icons.campaign_outlined,
              '寻车',
              () => pushPage(c, FindCarPage(state: state)),
            ),
            MenuItem(
              Icons.history_rounded,
              '指令记录',
              () => pushPage(c, CommandHistoryPage(state: state)),
            ),
          ]),
        ],
      );
    },
  );

  Widget _tile(
    BuildContext c,
    IconData icon,
    String title,
    String detail,
    Widget page,
  ) => PressScale(
    child: SoftCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: () => pushPage(c, page),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconBadge(icon, size: 44),
              const SizedBox(height: 22),
              Text(title, style: type(16, weight: FontWeight.w600)),
              const SizedBox(height: 5),
              Text(detail, style: type(12, color: mutedOf(c))),
            ],
          ),
        ),
      ),
    ),
  );
}
