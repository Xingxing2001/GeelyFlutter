import 'package:material_ui/material_ui.dart';
import '../models/app_state.dart';
import '../models/control_command.dart';
import 'components.dart';
import 'design.dart';
import 'control_pages.dart';
import 'climate_page.dart';
import 'seat_page.dart';
import 'vehicle_pages.dart';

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
                '平均油耗',
                state.value('runningStatus', 'aveFuelConsumption'),
                '升/百公里',
                semantic:
                    '平均油耗 ${state.value('runningStatus', 'aveFuelConsumption')} L/100km',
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
                  state.locked == null
                      ? '车锁'
                      : state.locked!
                      ? '解锁'
                      : '锁车',
                  state.isDriving
                      ? '行驶中暂不可用'
                      : state.locked == null
                      ? '车锁状态待同步'
                      : state.locked!
                      ? '车门已锁定'
                      : '车门未锁',
                  state.locked == false ? 'unlock' : 'lock',
                  state.remoteBlocked
                      ? null
                      : () => runControl(
                          c,
                          state,
                          ControlCommand.lock(state.locked != true),
                        ),
                  accent: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _action(
                  c,
                  '空调调节',
                  '车内 ${state.value('climateStatus', 'interiorTemp')}°',
                  'climate',
                  () => pushPage(c, ClimatePage(state: state)),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: gap),
        SizedBox(
          height: height,
          child: Row(
            children: [
              Expanded(
                child: _action(
                  c,
                  '门窗',
                  '开合状态',
                  'window',
                  () => pushPage(c, WindowsPage(state: state)),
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
  }) => Expanded(
    child: Semantics(
      label: semantic,
      excludeSemantics: true,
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
          Text(label, style: type(11, color: mutedOf(c))),
        ],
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
      child: InkWell(
        onTap: action,
        borderRadius: BorderRadius.circular(16),
        child: Opacity(
          opacity: action == null ? .35 : 1.0,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Column(
              children: [
                Container(
                  width: compact ? 44 : 49,
                  height: compact ? 44 : 49,
                  decoration: BoxDecoration(
                    color: Theme.of(c).colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(16),
                  ),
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
  );
  Widget _action(
    BuildContext c,
    String title,
    String subtitle,
    String icon,
    VoidCallback? action, {
    bool accent = false,
    bool small = false,
  }) => Semantics(
    button: true,
    enabled: action != null,
    label: '$title，$subtitle',
    excludeSemantics: true,
    onTap: action,
    child: Material(
      color: accent
          ? (action == null
                ? Theme.of(c).colorScheme.surfaceContainerHigh
                : AppColors.primary)
          : Theme.of(c).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(18),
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
                color: accent && action != null
                    ? Colors.white
                    : Theme.of(c).colorScheme.onSurfaceVariant,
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
                      style: type(
                        small ? 13 : 16,
                        color: accent && action != null ? Colors.white : null,
                        weight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type(
                        small ? 10 : 11,
                        color: accent && action != null
                            ? const Color(0xffd8eaff)
                            : mutedOf(c),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
