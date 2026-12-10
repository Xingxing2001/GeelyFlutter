import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../services/app_log.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../api/features.dart';
import '../models/app_state.dart';
import 'components.dart';
import 'design.dart';
import 'fence_pages.dart';
import 'appearance_page.dart';
import 'car_color_page.dart';

/// Status groups needed to verify field names. No identity, place or time.
String statusDiagnostics(AppState state) =>
    const JsonEncoder.withIndent('  ').convert({
      for (final g in [
        'drivingSafetyStatus',
        'climateStatus',
        'runningStatus',
        'additionalMaintenanceStatus',
      ])
        if (state.status[g] is Map)
          g: {
            for (final e in (state.status[g] as Map).entries)
              if (e.value is num ||
                  e.value is bool ||
                  (e.value is String && (e.value as String).length < 16))
                '${e.key}': e.value,
          },
      'engineStatus': state.status['basic'] is Map
          ? state.status['basic']['engineStatus']
          : null,
    });

class SettingsPage extends StatelessWidget {
  final AppState state;
  const SettingsPage({super.key, required this.state});
  @override
  Widget build(BuildContext c) => AppPage(
    title: '账号与设置',
    child: StateView(
      state: state,
      builder: (c) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          MenuGroup([
            MenuItem(
              Icons.palette_outlined,
              '爱车颜色',
              () => pushPage(c, CarColorPage(state: state)),
              detail: carColorName(state),
            ),
            MenuItem(
              Icons.contrast_rounded,
              '显示模式',
              () => pushPage(c, AppearancePage(store: state.appearance)),
              detail: state.appearance.name,
            ),
            MenuItem(
              Icons.system_update_outlined,
              '检查更新',
              () => pushPage(c, const UpdatePage()),
              detail: '暂未开放',
            ),
            MenuItem(Icons.fact_check_outlined, '复制车况数据', () async {
              await Clipboard.setData(
                ClipboardData(text: statusDiagnostics(state)),
              );
              if (c.mounted) toast(c, '已复制，不含车架号和位置', success: true);
            }),
          ]),
          const SizedBox(height: 14),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('隐私显示', style: type(17, weight: FontWeight.w500)),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('隐藏车牌'),
                  subtitle: const Text('在通用页面隐藏完整车牌'),
                  value: state.garage.preference('maskPlate'),
                  onChanged: (v) => state.garage.setPreference('maskPlate', v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('隐藏爱车模型'),
                  subtitle: const Text('爱车页保留仪表与常用功能'),
                  value: state.garage.preference('hideCar'),
                  onChanged: (v) => state.garage.setPreference('hideCar', v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SoftCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.notifications_none_rounded),
                  title: const Text('车辆通知'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => pushPage(c, NotificationsPage(state: state)),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.radar_rounded),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  title: const Text('围栏提醒'),
                  subtitle: const Text('同步位置时生成进入/离开事件'),
                  value: state.garage.preference('fenceAlerts', fallback: true),
                  onChanged: (v) =>
                      state.garage.setPreference('fenceAlerts', v),
                ),
                ListTile(
                  leading: const Icon(Icons.lock_outline_rounded),
                  title: const Text('数据与隐私'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => pushPage(c, const PrivacyPage()),
                ),
                ListTile(
                  leading: const Icon(Icons.help_outline_rounded),
                  title: const Text('帮助与反馈'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => pushPage(c, const HelpPage()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SizedBox.shrink(),
          const SizedBox(height: 22),
          OutlinedButton(
            onPressed: () async {
              if (await confirm(
                c,
                '清除本机缓存？',
                '清除最近的车况缓存，保留当前登录与本机记录。',
                action: '清除',
                danger: true,
              )) {
                state.garage.data.remove('snapshot');
                await state.garage.save();
                if (c.mounted) {
                  toast(c, '车况缓存已清除', success: true);
                }
              }
            },
            child: const Text('清除车况缓存'),
          ),
        ],
      ),
    ),
  );
}

class NotificationsPage extends StatefulWidget {
  final AppState state;
  const NotificationsPage({super.key, required this.state});
  @override
  State<NotificationsPage> createState() => _NotificationsState();
}

class _NotificationsState extends State<NotificationsPage> {
  int tab = 0;
  late Future<dynamic> future;
  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    future = widget.state.selected == null
        ? Future.value([])
        : widget.state.client.messages(widget.state.selected!);
  }

  @override
  Widget build(BuildContext c) => AppPage(
    title: '通知中心',
    actions: [
      IconButton(
        tooltip: '刷新通知',
        onPressed: () => setState(load),
        icon: const Icon(Icons.refresh_rounded),
      ),
    ],
    child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('车辆通知')),
            ButtonSegment(value: 1, label: Text('提醒')),
          ],
          selected: {tab},
          onSelectionChanged: (s) => setState(() => tab = s.first),
        ),
        const SizedBox(height: 20),
        if (tab == 1)
          StateView(
            state: widget.state,
            builder: (c) {
              final rows = [
                ...widget.state.garage.records('fenceEvents', widget.state.vin),
                ...widget.state.garage.records('notices', widget.state.vin),
              ];
              return Column(
                children: [
                  if (rows.isEmpty)
                    const EmptyView('暂无提醒', '开启围栏并同步位置后，在这里查看事件。'),
                  for (final r in rows)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: SoftCard(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.radar_rounded),
                          title: Text(
                            '${r['title'] ?? '${r['event']} ${r['name']}'}',
                          ),
                          subtitle: Text(displayTime(r['time'])),
                          onTap: () =>
                              pushPage(c, FenceEventsPage(state: widget.state)),
                        ),
                      ),
                    ),
                ],
              );
            },
          )
        else
          FutureBuilder(
            future: future,
            builder: (c, s) {
              if (s.connectionState != ConnectionState.done) {
                return const Center(
                  child: CircularProgressIndicator(strokeWidth: 2),
                );
              }
              if (s.hasError) {
                return EmptyView(
                  '车辆消息暂不可用',
                  '${s.error}',
                  onRetry: () => setState(load),
                );
              }
              final rows = objectList(s.data);
              return Column(
                children: [
                  if (rows.isEmpty) const EmptyView('暂无车辆消息', '有新消息时会在这里通知你。'),
                  for (final r in rows)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: SoftCard(
                        padding: EdgeInsets.zero,
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(16),
                          leading: const Icon(Icons.notifications_none_rounded),
                          title: Text(
                            '${r['title'] ?? r['msgTitle'] ?? '车辆消息'}',
                          ),
                          subtitle: Text(
                            displayTime(r['createTime'] ?? r['time']),
                          ),
                          onTap: () => showMessage(
                            c,
                            '${r['title'] ?? r['msgTitle'] ?? '车辆消息'}',
                            '${r['content'] ?? r['msgContent'] ?? '暂无正文'}',
                            action: '关闭',
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    ),
  );
}

class SoftwarePage extends StatelessWidget {
  final AppState state;
  const SoftwarePage({super.key, required this.state});
  @override
  Widget build(BuildContext c) => AppPage(
    title: '软件信息',
    child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        SoftCard(
          child: FutureBuilder(
            future: PackageInfo.fromPlatform(),
            builder: (c, s) => Column(
              children: [
                const SizedBox(width: double.infinity, height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Image.asset(
                    'assets/images/app-icon.png',
                    width: 96,
                    height: 96,
                    semanticLabel: 'Geely Relay 应用图标',
                  ),
                ),
                const SizedBox(height: 18),
                Text('Geely Relay', style: type(24, weight: FontWeight.w500)),
                InfoRow('客户端版本', s.data?.version ?? '—'),
                const SizedBox.shrink(),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        SoftCard(
          child: AsyncPanel(
            load: () async {
              final d = await state.client.ota(state.selected!);
              final data = d is Map ? d : {};
              final current = data['currentVehicleVersion'];
              final target = data['targetVehicleVersion'];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('车辆软件', style: type(17, weight: FontWeight.w500)),
                  InfoRow(
                    '当前版本',
                    '${current is Map ? current["displayVersion"] ?? "—" : "—"}',
                  ),
                  InfoRow(
                    '可用版本',
                    '${target is Map ? target["displayVersion"] ?? "暂无新版本" : "暂无新版本"}',
                  ),
                  InfoRow(
                    '更新任务',
                    data['hasNewAssignment'] == true ? '有可用更新' : '暂无新任务',
                  ),
                  for (final key in [
                    'version',
                    'currentVersion',
                    'softwareVersion',
                    'targetVersion',
                    'updateStatus',
                    'versionName',
                  ])
                    if (data[key] != null)
                      InfoRow(
                        {
                          'version': '版本',
                          'currentVersion': '当前版本',
                          'softwareVersion': '软件版本',
                          'targetVersion': '目标版本',
                          'updateStatus': '更新状态',
                          'versionName': '版本名称',
                        }[key]!,
                        '${data[key]}',
                      ),
                  const SizedBox(height: 12),
                  const SizedBox.shrink(),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});
  @override
  Widget build(BuildContext c) => const AppPage(
    title: '数据与隐私',
    child: SingleChildScrollView(
      padding: EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '你的数据，留在你的设备',
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.w500),
          ),
          SizedBox(height: 24),
          Text(
            '账号登录与车辆服务\n手机号、验证码和车辆请求直接发送至吉利官方服务。登录会话由系统安全存储保护。\n\n地图服务\n车辆位置经坐标转换后用于高德地图、地址解析与路线规划。只有点击手机位置或路线规划时才申请手机定位权限。\n\n本机记录\n围栏和用车账本保存在本机，行程由车辆服务读取。本机围栏和加油提醒在同步车况时检测，App 关闭期间不持续监测。\n\n退出与导出\n退出登录会清除本机会话和记录。需要保留的行程、加油或费用记录，请先导出。导出文件由你自行选择接收应用。',
            style: TextStyle(fontSize: 14, height: 1.8),
          ),
        ],
      ),
    ),
  );
}

class UpdatePage extends StatelessWidget {
  const UpdatePage({super.key});
  @override
  Widget build(BuildContext c) => AppPage(
    title: '检查更新',
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 36),
          Icon(
            Icons.system_update_outlined,
            size: 56,
            color: Theme.of(c).colorScheme.primary,
          ),
          const SizedBox(height: 22),
          Text('Geely Relay', style: type(24, weight: FontWeight.w500)),
          const SizedBox(height: 8),
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (c, s) => Text(
              s.hasData ? '当前版本 ${s.data!.version}' : '正在读取版本',
              style: type(14, color: mutedOf(c)),
            ),
          ),
          const SizedBox(height: 28),
          Text('在线更新暂未开放', style: type(17, weight: FontWeight.w500)),
          const SizedBox(height: 8),
          Text('新版本安装包可通过现有渠道获取', style: type(13, color: mutedOf(c))),
        ],
      ),
    ),
  );
}

class HelpPage extends StatefulWidget {
  const HelpPage({super.key});
  @override
  State<HelpPage> createState() => _HelpState();
}

class _HelpState extends State<HelpPage> {
  bool exporting = false;
  Future<void> exportLogs() async {
    if (exporting) return;
    setState(() => exporting = true);
    try {
      final info = await PackageInfo.fromPlatform();
      final text = await AppLog.instance.export(info.version);
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/geely-diagnostics-${DateTime.now().millisecondsSinceEpoch}.json',
      );
      await file.writeAsString(text, flush: true);
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/json')],
          title: 'Geely Relay 诊断日志',
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (_) {
      if (mounted) toast(context, '日志导出失败，请重试', success: false);
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  @override
  Widget build(BuildContext c) => AppPage(
    title: '帮助与反馈',
    child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('遇到问题？', style: type(25, weight: FontWeight.w500)),
        const SizedBox(height: 8),
        Text('复现问题后导出日志，便于核对发生时间与请求结果。', style: type(13, color: mutedOf(c))),
        const SizedBox(height: 20),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.description_outlined, size: 26),
                  const SizedBox(width: 12),
                  Text('诊断日志', style: type(18, weight: FontWeight.w500)),
                  const Spacer(),
                  ListenableBuilder(
                    listenable: AppLog.instance,
                    builder: (c, _) => Text(
                      '${AppLog.instance.events.length} 条',
                      style: type(12, color: mutedOf(c)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '包含接口类别、耗时和执行状态。登录凭据、手机号、车架号和位置均不写入日志。',
                style: type(12, color: mutedOf(c)),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: exporting ? null : exportLogs,
                icon: const Icon(Icons.ios_share_rounded, size: 18),
                label: Text(exporting ? '正在导出…' : '导出日志'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: exporting
                    ? null
                    : () async {
                        if (await confirm(
                          c,
                          '清除诊断日志？',
                          '清除本机保留的诊断事件。',
                          action: '清除',
                          danger: true,
                        )) {
                          try {
                            await AppLog.instance.clear();
                          } catch (_) {
                            if (c.mounted) {
                              toast(c, '日志清除失败，请重试', success: false);
                            }
                            return;
                          }
                          if (c.mounted) toast(c, '诊断日志已清除', success: true);
                        }
                      },
                child: const Text('清除诊断日志'),
              ),
            ],
          ),
        ),
        const SectionTitle('常见问题'),
        for (final item in const [
          ('车况为什么不是实时的？', '显示最近一次车辆上报。车辆休眠或网络较弱时，上报时间可能较早。'),
          ('车控提示结果待确认怎么办？', '先刷新车辆状态核对实际变化，结果未明确前请勿重复提交。'),
          ('为什么部分功能不可用？', '功能由车辆配置、账号权限和车辆状态共同决定。'),
          ('为什么没有历史行程？', '行车日志由车辆服务提供。请检查车辆是否开启行车日志，或稍后刷新。'),
          ('如何反馈问题？', '记录页面名称、发生时间和错误提示，附上导出的诊断日志及必要截图。'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SoftCard(
              padding: EdgeInsets.zero,
              child: ExpansionTile(
                title: Text(item.$1, style: type(14)),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                children: [Text(item.$2, style: type(13, color: mutedOf(c)))],
              ),
            ),
          ),
      ],
    ),
  );
}
