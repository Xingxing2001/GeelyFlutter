import 'package:material_ui/material_ui.dart';
import '../models/app_state.dart';
import '../models/control_command.dart';
import 'components.dart';
import 'design.dart';
import 'control_pages.dart';
import 'climate_page.dart';
import 'seat_page.dart';
import 'vehicle_pages.dart';
import 'record_pages.dart';
import '../models/real_fuel.dart';

/// Where the fuel figure comes from.
void showFuelSheet(
  BuildContext context,
  AppState state,
) => showModalBottomSheet(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (c) => StateView(
    state: state,
    builder: (c) {
      final f = state.realFuel;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('近 500 公里油耗', style: type(14, color: mutedOf(c))),
              const SizedBox(height: 8),
              Figure(
                f?.text ?? '—',
                'L/100km',
                size: 44,
                weight: FontWeight.w300,
              ),
              const SizedBox(height: 6),
              Text(
                f == null
                    ? '数据还不够，再开一段路就能算出来'
                    : '${f.source} · 统计 ${f.km.round()} 公里',
                style: type(13, color: mutedOf(c)),
              ),
              const SizedBox(height: 20),
              InfoRow(
                '仪表累计平均',
                state.value('runningStatus', 'aveFuelConsumption') == '—'
                    ? '—'
                    : '${state.value('runningStatus', 'aveFuelConsumption')} L/100km',
              ),
              const SizedBox(height: 10),
              Text(switch (f?.source) {
                '加油实测' => '按两次加满之间实际加了多少升、开了多少公里计算，最准。',
                '油箱实测' =>
                  '按油表下降和里程计算，油箱以 ${RealFuel.tankLitres.round()} 升估算。记录两次加满后会更准。',
                '行程统计' => '暂按每次行程的油耗加权，数据来自车辆，可能偏乐观。记录两次加满后，会换成实际加油量计算。',
                _ => '记录两次加满后，按实际加油量计算，最准。',
              }, style: type(13, color: mutedOf(c)).copyWith(height: 1.5)),
              const SizedBox(height: 22),
              FilledButton(
                onPressed: () {
                  Navigator.pop(c);
                  pushPage(context, RecordsPage(state: state, fuel: true));
                },
                child: const Text('记一笔加油'),
              ),
            ],
          ),
        ),
      );
    },
  ),
);

class HomeTiles extends StatelessWidget {
  final AppState state;
  final bool compact;
  const HomeTiles({super.key, required this.state, this.compact = false});
  @override
  Widget build(BuildContext c) {
    final gap = compact ? 6.0 : 10.0;
    final height = 48 + 14 * MediaQuery.textScalerOf(c).scale(1);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(vertical: compact ? 5 : 10),
          child: Row(
            children: [
              _metric(
                c,
                '续航',
                state.value('basic', 'distanceToEmpty'),
                '公里',
                semantic: '续航 ${state.value('basic', 'distanceToEmpty')} 公里',
              ),
              _metric(
                c,
                '近500km油耗',
                state.realFuel?.text ?? '—',
                '升/百公里',
                semantic: '近500公里油耗 ${state.realFuel?.text ?? '—'} L/100km',
                onTap: () => showFuelSheet(c, state),
              ),
              _metric(
                c,
                '总里程',
                state.value('additionalMaintenanceStatus', 'odometer'),
                '公里',
                semantic:
                    '总里程 ${state.value('additionalMaintenanceStatus', 'odometer')} km',
              ),
            ],
          ),
        ),
        SizedBox(height: gap),
        Row(
          children: [
            _quick(
              c,
              '关闭车窗',
              'window',
              state.remoteBlocked
                  ? null
                  : () => runControl(
                      c,
                      state,
                      ControlCommand.window('window', false),
                    ),
            ),
            _quick(
              c,
              '一键强冷',
              'climate',
              state.remoteBlocked
                  ? null
                  : () => runControl(
                      c,
                      state,
                      ControlCommand.climatePreset(cool: true),
                    ),
            ),
            _quick(
              c,
              '车辆健康',
              'home',
              () => pushPage(c, HealthPage(state: state)),
            ),
            _quick(
              c,
              '闪灯寻车',
              'light',
              state.remoteBlocked
                  ? null
                  : () => runControl(
                      c,
                      state,
                      ControlCommand.find('light-flash'),
                    ),
            ),
          ],
        ),
        SizedBox(height: gap),
        SizedBox(
          height: height,
          child: Row(
            children: [
              Expanded(
                child: _action(
                  c,
                  '空调',
                  '车内 ${state.value('climateStatus', 'interiorTemp')}°',
                  'climate',
                  () => pushPage(c, ClimatePage(state: state)),
                  small: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _action(
                  c,
                  '座椅',
                  '加热通风',
                  'seat',
                  () => pushPage(c, SeatPage(state: state)),
                  small: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _action(
                  c,
                  '更多',
                  '全部车控',
                  'more',
                  () => pushPage(c, ControlsPage(state: state)),
                  small: true,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _metric(
    BuildContext c,
    String label,
    String value,
    String unit, {
    required String semantic,
    VoidCallback? onTap,
  }) => Expanded(
    child: Semantics(
      label: semantic,
      button: onTap != null,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            border: label == '续航'
                ? null
                : Border(
                    left: BorderSide(
                      color: Theme.of(c).colorScheme.outlineVariant,
                    ),
                  ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text.rich(
                  TextSpan(
                    text: value,
                    style: type(compact ? 21 : 23, weight: FontWeight.w600),
                    children: [TextSpan(text: ' $unit', style: type(10))],
                  ),
                ),
              ),
              const SizedBox(height: 5),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, style: type(11, color: mutedOf(c))),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  Widget _quick(
    BuildContext c,
    String title,
    String icon,
    VoidCallback? action,
  ) => Expanded(
    child: Semantics(
      button: true,
      enabled: action != null,
      label: title,
      excludeSemantics: true,
      onTap: action,
      child: PressScale(
        enabled: action != null,
        child: InkWell(
          onTap: action,
          splashFactory: NoSplash.splashFactory,
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          child: Opacity(
            opacity: action == null ? .35 : 1.0,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Column(
                children: [
                  Container(
                    width: compact ? 44 : 49,
                    height: compact ? 44 : 49,
                    decoration: premiumSurface(c, radius: 17),
                    alignment: Alignment.center,
                    child: LineIcon(
                      icon,
                      size: 25,
                      color: Theme.of(c).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(title, style: type(11, color: mutedOf(c))),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  Widget _action(
    BuildContext c,
    String title,
    String subtitle,
    String icon,
    VoidCallback? action, {
    bool small = false,
  }) => Semantics(
    button: true,
    enabled: action != null,
    label: '$title，$subtitle',
    excludeSemantics: true,
    onTap: action,
    child: PressScale(
      enabled: action != null,
      child: SoftCard(
        padding: EdgeInsets.zero,
        child: InkWell(
          onTap: action,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: small ? 10 : 14,
              vertical: 8,
            ),
            child: Row(
              children: [
                LineIcon(
                  icon,
                  size: small ? 23 : 26,
                  color: Theme.of(c).colorScheme.onSurface,
                ),
                SizedBox(width: small ? 7 : 11),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type(small ? 13 : 16, weight: FontWeight.w500),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type(small ? 10 : 11, color: mutedOf(c)),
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
  );
}
