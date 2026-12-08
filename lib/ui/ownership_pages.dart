import 'package:material_ui/material_ui.dart';
import '../models/app_state.dart';
import 'components.dart';
import 'design.dart';
import 'journey_review_page.dart';

class MonthlyReportPage extends StatelessWidget {
  final AppState state;
  const MonthlyReportPage({super.key, required this.state});
  @override
  Widget build(BuildContext context) => JourneyReviewPage(state: state);
}

class MaintenanceReminderPage extends StatefulWidget {
  final AppState state;
  const MaintenanceReminderPage({super.key, required this.state});
  @override
  State<MaintenanceReminderPage> createState() => _MaintenanceState();
}

class _MaintenanceState extends State<MaintenanceReminderPage> {
  late final TextEditingController days, km;
  @override
  void initState() {
    super.initState();
    days = TextEditingController(
      text: '${widget.state.garage.data['maintenanceDays'] ?? 30}',
    );
    km = TextEditingController(
      text: '${widget.state.garage.data['maintenanceKm'] ?? 1000}',
    );
  }

  @override
  void dispose() {
    days.dispose();
    km.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => AppPage(
    title: '保养提醒',
    child: StateView(
      state: widget.state,
      builder: (c) => ListView(
        padding: const EdgeInsets.all(22),
        children: [
          SoftCard(
            padding: EdgeInsets.zero,
            child: SwitchListTile(
              title: const Text('保养提醒'),
              subtitle: const Text('每次同步车况时检查剩余天数与里程'),
              value: widget.state.garage.preference('maintenanceAlerts'),
              onChanged: (v) =>
                  widget.state.garage.setPreference('maintenanceAlerts', v),
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: days,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: '剩余天数低于（天）'),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: km,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: '剩余里程低于（km）'),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () async {
              final d = int.tryParse(days.text), k = int.tryParse(km.text);
              if (d == null ||
                  k == null ||
                  d < 1 ||
                  d > 365 ||
                  k < 1 ||
                  k > 20000) {
                toast(c, '天数须为 1–365，里程须为 1–20000', success: false);
                return;
              }
              widget.state.garage.data['maintenanceDays'] = d;
              widget.state.garage.data['maintenanceKm'] = k;
              await widget.state.garage.save();
              if (c.mounted) {
                toast(c, '提醒条件已保存', success: true);
              }
            },
            child: const Text('保存提醒条件'),
          ),
          const SizedBox(height: 16),
          const SizedBox.shrink(),
        ],
      ),
    ),
  );
}
