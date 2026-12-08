import 'package:material_ui/material_ui.dart';
import '../api/geely_client.dart';
import '../models/app_state.dart';
import '../models/geo.dart';
import 'amap_view.dart';
import 'components.dart';
import 'design.dart';

class FenceListPage extends StatelessWidget {
  final AppState state;
  const FenceListPage({super.key, required this.state});
  @override
  Widget build(BuildContext c) => AppPage(
    title: '电子围栏',
    actions: [
      IconButton(
        tooltip: '围栏事件',
        onPressed: () => pushPage(c, FenceEventsPage(state: state)),
        icon: const Icon(Icons.history_rounded),
      ),
    ],
    bottom: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: FilledButton(
          onPressed: state.selected == null
              ? null
              : () => pushPage(c, FenceEditPage(state: state)),
          child: const Text('新建围栏'),
        ),
      ),
    ),
    child: StateView(
      state: state,
      builder: (c) {
        final rows = state.garage.records('fences', state.vin);
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const SizedBox.shrink(),
            const SizedBox(height: 18),
            if (rows.isEmpty)
              const EmptyView(
                '添加常用地点',
                '为家、公司或常用停车点设置范围',
                icon: Icons.radar_rounded,
              ),
            for (final f in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SoftCard(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.radar_rounded),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${f['name']}',
                                  style: type(18, weight: FontWeight.w500),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  '半径 ${f['radius']} m',
                                  style: type(12, color: mutedOf(c)),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: f['enabled'] == true,
                            onChanged: (v) async {
                              try {
                                await state.garage.upsert('fences', state.vin, {
                                  ...f,
                                  'enabled': v,
                                });
                              } catch (e) {
                                if (c.mounted) {
                                  toast(c, '保存失败，请重试', success: false);
                                }
                              }
                            },
                          ),
                        ],
                      ),
                      const Divider(),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${f['enter'] == true ? '进入提醒 ' : ''}${f['exit'] == true ? '离开提醒' : ''}',
                              style: type(12, color: mutedOf(c)),
                            ),
                          ),
                          TextButton(
                            onPressed: () => pushPage(
                              c,
                              FenceEditPage(state: state, existing: f),
                            ),
                            child: const Text('编辑'),
                          ),
                          IconButton(
                            tooltip: '删除围栏',
                            onPressed: () async {
                              if (await confirm(
                                c,
                                '删除围栏？',
                                '将删除本机的这个围栏，已有事件会保留。',
                                action: '删除',
                                danger: true,
                              )) {
                                await state.garage.remove(
                                  'fences',
                                  '${f['id']}',
                                );
                              }
                            },
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class FenceEditPage extends StatefulWidget {
  final AppState state;
  final Json? existing;
  const FenceEditPage({super.key, required this.state, this.existing});
  @override
  State<FenceEditPage> createState() => _FenceEditState();
}

class _FenceEditState extends State<FenceEditPage> {
  final map = GlobalKey<AmapViewState>();
  late final TextEditingController name;
  GeoPoint? point;
  double radius = 500;
  bool enter = true, exit = true, saving = false, dirty = false;
  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    name = TextEditingController(text: e?['name'] ?? '');
    point = e == null
        ? widget.state.point
        : GeoPoint((e['lat'] as num).toDouble(), (e['lon'] as num).toDouble());
    radius = (e?['radius'] as num?)?.toDouble() ?? 500;
    enter = e?['enter'] != false;
    exit = e?['exit'] != false;
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> draw() async {
    if (point != null) {
      await map.currentState?.command('showFence', {
        ...point!.json(),
        'radius': radius,
      });
    }
  }

  Future<void> save() async {
    if (name.text.trim().isEmpty || point == null) {
      toast(context, '请输入名称并在地图选择位置', success: false);
      return;
    }
    if (!enter && !exit) {
      toast(context, '请至少选择一种提醒', success: false);
      return;
    }
    setState(() => saving = true);
    try {
      await widget.state.garage.upsert('fences', widget.state.vin, {
        ...?widget.existing,
        'name': name.text.trim(),
        'lat': point!.lat,
        'lon': point!.lon,
        'radius': radius.round(),
        'enter': enter,
        'exit': exit,
        'enabled': widget.existing?['enabled'] ?? true,
      });
      if (mounted) {
        dirty = false;
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        toast(context, '保存失败，请重试', success: false);
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext c) => PopScope(
    canPop: !dirty,
    onPopInvokedWithResult: (didPop, result) async {
      if (!didPop &&
          await confirm(
            c,
            '放弃修改？',
            '未保存的围栏修改会丢失。',
            action: '放弃',
            danger: true,
          ) &&
          c.mounted) {
        setState(() => dirty = false);
        Navigator.pop(c);
      }
    },
    child: AppPage(
      title: widget.existing == null ? '新建围栏' : '编辑围栏',
      bottom: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: FilledButton(
            onPressed: saving ? null : save,
            child: Text(saving ? '正在保存…' : '保存'),
          ),
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SizedBox(
            height: 275,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: AmapView(
                key: map,
                service: widget.state.amap,
                point: point,
                onReady: (_) => draw(),
                onPicked: (p) {
                  setState(() {
                    point = p;
                    dirty = true;
                  });
                  draw();
                },
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text('点击地图选择位置 · 应用内提醒', style: type(12, color: mutedOf(c))),
          const SizedBox(height: 18),
          TextField(
            controller: name,
            maxLength: 24,
            onChanged: (_) => dirty = true,
            decoration: const InputDecoration(
              labelText: '围栏名称',
              hintText: '例如：家、公司',
            ),
          ),
          const SizedBox(height: 10),
          SoftCard(
            child: Column(
              children: [
                InfoRow('范围半径', '${radius.round()} m'),
                Slider(
                  value: radius,
                  min: 100,
                  max: 3000,
                  divisions: 29,
                  onChanged: (v) {
                    setState(() {
                      radius = v;
                      dirty = true;
                    });
                    draw();
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('进入提醒'),
                  value: enter,
                  onChanged: (v) => setState(() {
                    enter = v;
                    dirty = true;
                  }),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('离开提醒'),
                  value: exit,
                  onChanged: (v) => setState(() {
                    exit = v;
                    dirty = true;
                  }),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class FenceEventsPage extends StatelessWidget {
  final AppState state;
  const FenceEventsPage({super.key, required this.state});
  @override
  Widget build(BuildContext c) => AppPage(
    title: '围栏事件',
    child: StateView(
      state: state,
      builder: (c) {
        final rows = state.garage.records('fenceEvents', state.vin);
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const SizedBox.shrink(),
            if (rows.isEmpty)
              const EmptyView('暂无围栏事件', '开启围栏并同步车辆位置后，事件会显示在这里。'),
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: SoftCard(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      r['event'] == '进入'
                          ? Icons.login_rounded
                          : Icons.logout_rounded,
                    ),
                    title: Text('${r['event']} ${r['name']}'),
                    subtitle: Text(displayTime(r['time'])),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}
