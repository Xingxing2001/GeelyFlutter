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
import 'car_color_page.dart';
import 'car_view.dart';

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
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 120),
          children: [
            Row(
              children: [
                Container(
                  width: 68,
                  height: 68,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Theme.of(c).colorScheme.surfaceContainerHigh,
                  ),
                  alignment: Alignment.center,
                  child: state.avatarUrl == null
                      ? const LineIcon('user', size: 32)
                      : Image.network(
                          state.avatarUrl!,
                          width: 68,
                          height: 68,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const LineIcon('user', size: 32),
                        ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.nickname ?? masked,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type(22, weight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        state.nickname == null ? '已连接吉利账号' : masked,
                        style: type(13, color: mutedOf(c)),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: '同步头像昵称',
                  onPressed: state.profileLoading ? null : state.loadProfile,
                  icon: const Icon(Icons.sync_rounded),
                ),
                IconButton(
                  tooltip: '账号设置',
                  onPressed: () => pushPage(c, SettingsPage(state: state)),
                  icon: const Icon(Icons.settings_outlined),
                ),
              ],
            ),
            const SizedBox(height: 22),
            PressScale(
              child: SoftCard(
                padding: EdgeInsets.zero,
                child: InkWell(
                  onTap: () => pushPage(c, VehiclesPage(state: state)),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: 132,
                      minWidth: double.infinity,
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          right: -44,
                          bottom: -4,
                          width: 270,
                          height: 128,
                          child: CarView(CarLook.of(state)),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      '${state.selected?['seriesName'] ?? '我的车辆'}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: type(18, weight: FontWeight.w600),
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 20,
                                    color: mutedOf(c),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                state.plate,
                                style: type(13, color: mutedOf(c)),
                              ),
                              const SizedBox(height: 26),
                              Text(
                                state.cars.length > 1
                                    ? '${state.cars.length} 台车辆'
                                    : '车辆管理',
                                style: type(12, color: mutedOf(c)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SoftCard(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(
                children: [
                  for (final e in [
                    (
                      '车辆分享',
                      Icons.people_outline_rounded,
                      SharingPage(state: state) as Widget,
                    ),
                    (
                      '电子围栏',
                      Icons.radar_rounded,
                      FenceListPage(state: state) as Widget,
                    ),
                    (
                      '车辆健康',
                      Icons.monitor_heart_outlined,
                      HealthPage(state: state) as Widget,
                    ),
                    (
                      '通知中心',
                      Icons.notifications_none_rounded,
                      NotificationsPage(state: state) as Widget,
                    ),
                  ])
                    Expanded(
                      child: Semantics(
                        button: true,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => pushPage(c, e.$3),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Column(
                              children: [
                                Icon(
                                  e.$2,
                                  size: 26,
                                  color: Theme.of(c).colorScheme.onSurface,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  e.$1,
                                  maxLines: 1,
                                  style: type(12, color: mutedOf(c)),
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
            const SectionTitle('用车'),
            MenuGroup([
              MenuItem(
                Icons.directions_car_outlined,
                '车辆资料',
                () => pushPage(c, VehicleDetailsPage(state: state)),
              ),
              MenuItem(
                Icons.account_balance_wallet_outlined,
                '用车账本',
                () => pushPage(c, RecordsPage(state: state)),
              ),
              MenuItem(
                Icons.local_gas_station_outlined,
                '加油记录',
                () => pushPage(c, RecordsPage(state: state, fuel: true)),
              ),
              MenuItem(
                Icons.build_outlined,
                '保养提醒',
                () => pushPage(c, MaintenanceReminderPage(state: state)),
              ),
              MenuItem(
                Icons.history_rounded,
                '指令记录',
                () => pushPage(c, CommandHistoryPage(state: state)),
              ),
            ]),
            const SectionTitle('服务与设置'),
            MenuGroup([
              MenuItem(
                Icons.palette_outlined,
                '爱车颜色',
                () => pushPage(c, CarColorPage(state: state)),
              ),
              MenuItem(
                Icons.shield_outlined,
                '账号与隐私',
                () => pushPage(c, SettingsPage(state: state)),
              ),
              MenuItem(
                Icons.system_update_alt_rounded,
                '软件信息',
                () => pushPage(c, SoftwarePage(state: state)),
              ),
              MenuItem(
                Icons.help_outline_rounded,
                '帮助与反馈',
                () => pushPage(c, const HelpPage()),
              ),
            ]),
            const SizedBox(height: 24),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                foregroundColor: Theme.of(c).colorScheme.error,
                backgroundColor: Theme.of(c).colorScheme.surfaceContainerLow,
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
}
