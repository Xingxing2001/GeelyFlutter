import 'package:material_ui/material_ui.dart';
import '../models/app_state.dart';
import 'design.dart';
import 'components.dart';
import 'vehicle_pages.dart';
import 'control_pages.dart';
import 'fence_pages.dart';
import 'share_pages.dart';
import 'settings_pages.dart';
import 'record_pages.dart';
import 'ownership_pages.dart';
import 'app_background.dart';
import 'journey_review_page.dart';

class ProfilePage extends StatelessWidget {
  final AppState state;
  const ProfilePage({super.key, required this.state});
  @override
  Widget build(BuildContext c) {
    final phone = state.phone;
    final masked = phone.length == 11
        ? '${phone.substring(0, 3)}  ••••  ${phone.substring(7)}'
        : '吉利车主';
    return AppBackground(
      store: state.appearance,
      style: BackdropStyle.soft,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 125),
          children: [
            Row(
              children: [
                Text('我的', style: type(27, weight: FontWeight.w600)),
                IconButton(
                  tooltip: '同步头像昵称',
                  onPressed: state.profileLoading ? null : state.loadProfile,
                  icon: const Icon(Icons.sync_rounded),
                ),
                const Spacer(),
                IconButton(
                  tooltip: '账号设置',
                  onPressed: () => pushPage(c, SettingsPage(state: state)),
                  icon: const Icon(Icons.settings_outlined),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Glass(
                  radius: 28,
                  padding: const EdgeInsets.all(17),
                  child: state.avatarUrl == null
                      ? const LineIcon('user', size: 30)
                      : ClipOval(
                          child: Image.network(
                            state.avatarUrl!,
                            width: 42,
                            height: 42,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                const LineIcon('user', size: 30),
                          ),
                        ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.nickname ?? masked,
                        style: type(21, weight: FontWeight.w500),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.verified_user_outlined, size: 13),
                          const SizedBox(width: 5),
                          Text(
                            state.nickname == null ? '已连接吉利账号' : masked,
                            style: type(12, color: mutedOf(c)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),
            SoftCard(
              padding: EdgeInsets.zero,
              child: InkWell(
                onTap: () => pushPage(c, VehiclesPage(state: state)),
                child: Padding(
                  padding: const EdgeInsets.all(15),
                  child: Row(
                    children: [
                      Image.asset(
                        'assets/images/car.png',
                        width: 100,
                        height: 72,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              state.selected?['seriesName'] ?? '我的车辆',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type(16, weight: FontWeight.w500),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              state.plate,
                              style: type(12, color: mutedOf(c)),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: _shortcut(
                    c,
                    '车辆分享',
                    Icons.people_outline_rounded,
                    SharingPage(state: state),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _shortcut(
                    c,
                    '电子围栏',
                    Icons.radar_rounded,
                    FenceListPage(state: state),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _shortcut(
                    c,
                    '车辆健康',
                    Icons.monitor_heart_outlined,
                    HealthPage(state: state),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text('用车生活', style: type(14, color: mutedOf(c))),
            const SizedBox(height: 12),
            SoftCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _tile(
                    c,
                    '加油记录',
                    Icons.local_gas_station_outlined,
                    RecordsPage(state: state, fuel: true),
                  ),
                  _divider(),
                  _tile(
                    c,
                    '用车账本',
                    Icons.receipt_long_outlined,
                    RecordsPage(state: state),
                  ),
                  _divider(),
                  _tile(
                    c,
                    '旅程回顾',
                    Icons.calendar_month_outlined,
                    JourneyReviewPage(state: state),
                  ),
                  _divider(),
                  _tile(
                    c,
                    '保养提醒',
                    Icons.build_circle_outlined,
                    MaintenanceReminderPage(state: state),
                  ),
                  _divider(),
                  _tile(
                    c,
                    '指令记录',
                    Icons.history_rounded,
                    CommandHistoryPage(state: state),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SoftCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _tile(
                    c,
                    '车辆通知',
                    Icons.notifications_none_rounded,
                    NotificationsPage(state: state),
                  ),
                  _divider(),
                  _tile(
                    c,
                    '账号与隐私',
                    Icons.shield_outlined,
                    SettingsPage(state: state),
                  ),
                  _divider(),
                  _tile(
                    c,
                    '软件信息',
                    Icons.system_update_alt_rounded,
                    SoftwarePage(state: state),
                  ),
                  _divider(),
                  _tile(
                    c,
                    '帮助与反馈',
                    Icons.help_outline_rounded,
                    const HelpPage(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                foregroundColor: Theme.of(c).colorScheme.error,
                backgroundColor: Theme.of(c).colorScheme.surfaceContainerLow,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: state.busy
                  ? null
                  : () async {
                      if (await confirm(
                        c,
                        '退出登录？',
                        '将清除本机登录会话、缓存、围栏和记录。需保留的记录请先导出。',
                        action: '退出登录',
                        danger: true,
                      )) {
                        await state.logout();
                      }
                    },
              child: const Text('退出登录'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _shortcut(BuildContext c, String label, IconData icon, Widget page) =>
      SoftCard(
        padding: EdgeInsets.zero,
        child: InkWell(
          onTap: () => pushPage(c, page),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 17),
            child: Column(
              children: [
                IconBadge(icon, size: 44),
                const SizedBox(height: 10),
                Text(label, style: type(12, color: mutedOf(c))),
              ],
            ),
          ),
        ),
      );
  Widget _tile(BuildContext c, String name, IconData icon, Widget page) =>
      ListTile(
        leading: IconBadge(icon),
        title: Text(name, style: type(14)),
        trailing: const Icon(Icons.chevron_right_rounded, size: 19),
        onTap: () => pushPage(c, page),
      );
  Widget _divider() => const Divider(height: 1, indent: 70);
}
