import 'package:material_ui/material_ui.dart';
import '../models/app_state.dart';
import '../models/fuel_ledger.dart';
import 'components.dart';
import 'design.dart';
import 'record_pages.dart';
import 'journey_review_page.dart';
import 'vehicle_pages.dart';
import 'car_studio_page.dart';

class OwnerHub extends StatelessWidget {
  final AppState state;
  const OwnerHub({super.key, required this.state});
  @override
  Widget build(BuildContext c) => StateView(
    state: state,
    builder: (c) {
      final stats = FuelLedger.summary(
        state.garage.records('fuelLogs', state.vin),
        state.garage.records('expenses', state.vin),
      );
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 30, 20, 120),
        children: [
          const PageHeading('用车', ''),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('累计用车支出', style: type(13, color: mutedOf(c))),
                const SizedBox(height: 12),
                Text(
                  '¥ ${(stats['totalAmount'] as num).toStringAsFixed(2)}',
                  style: type(36, weight: FontWeight.w500),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: _value(c, '加满区间油耗', stats['lPer100'], 'L/100km'),
                    ),
                    Expanded(
                      child: _value(c, '百公里油费', stats['costPer100'], '元'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          for (final e in [
            (Icons.route_outlined, '旅程回顾', JourneyReviewPage(state: state)),
            (
              Icons.local_gas_station_outlined,
              '加油记录',
              RecordsPage(state: state, fuel: true),
            ),
            (
              Icons.account_balance_wallet_outlined,
              '用车账本',
              RecordsPage(state: state),
            ),
            (Icons.monitor_heart_outlined, '车辆健康', HealthPage(state: state)),
            (Icons.palette_outlined, '爱车外观', CarStudioPage(state: state)),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SoftCard(
                padding: EdgeInsets.zero,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  leading: IconBadge(e.$1),
                  title: Text(e.$2, style: type(16)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => pushPage(c, e.$3),
                ),
              ),
            ),
        ],
      );
    },
  );
  Widget _value(BuildContext c, String title, dynamic value, String unit) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${value is num ? value.toStringAsFixed(1) : '—'} $unit',
            style: type(17, weight: FontWeight.w500),
          ),
          const SizedBox(height: 6),
          Text(title, style: type(11, color: mutedOf(c))),
        ],
      );
}
