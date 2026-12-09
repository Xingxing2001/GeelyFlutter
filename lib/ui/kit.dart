import 'package:material_ui/material_ui.dart';
import 'design.dart';

/// ¥1,234.50
String money(num v, [int digits = 2]) {
  final s = v.toStringAsFixed(digits).split('.');
  final whole = s.first.replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]},',
  );
  return '¥$whole${s.length > 1 ? '.${s.last}' : ''}';
}

/// A figure with a quiet unit. Reads as one string.
class Figure extends StatelessWidget {
  final String value, unit;
  final double size;
  final FontWeight weight;
  final Color? color;
  const Figure(
    this.value,
    this.unit, {
    super.key,
    this.size = 24,
    this.weight = FontWeight.w600,
    this.color,
  });
  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text.rich(
      TextSpan(
        text: value,
        style: type(size, weight: weight, color: color),
        children: [
          if (unit.isNotEmpty)
            TextSpan(
              text: ' $unit',
              style: type(
                (size * .5).clamp(12, 18),
                color: mutedOf(context),
              ).copyWith(letterSpacing: 0),
            ),
        ],
      ),
      maxLines: 1,
    ),
  );
}

class SectionTitle extends StatelessWidget {
  final String text;
  final String? detail;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.detail, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 26, bottom: 12),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(text, style: type(18, weight: FontWeight.w600)),
          ),
        ),
        if (detail != null)
          Text(detail!, style: type(12, color: mutedOf(context))),
        ?trailing,
      ],
    ),
  );
}

class Reading {
  final IconData icon;
  final String label, value, unit;
  final bool alert;
  const Reading(
    this.icon,
    this.label,
    this.value, [
    this.unit = '',
    this.alert = false,
  ]);
}

/// Two-column instrument cards.
class ReadingGrid extends StatelessWidget {
  final List<Reading> items;
  const ReadingGrid(this.items, {super.key});
  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < items.length; i += 2)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _card(context, items[i])),
                const SizedBox(width: 10),
                Expanded(
                  child: i + 1 < items.length
                      ? _card(context, items[i + 1])
                      : const SizedBox(),
                ),
              ],
            ),
          ),
        ),
    ],
  );
  Widget _card(BuildContext context, Reading r) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: '${r.label} ${r.value}${r.unit}',
      excludeSemantics: true,
      child: SoftCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(
                  r.icon,
                  size: 17,
                  color: r.alert ? colors.error : colors.onSurfaceVariant,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    r.label,
                    style: type(13, color: colors.onSurfaceVariant),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Figure(
              r.value,
              r.value == '—' ? '' : r.unit,
              color: r.alert ? colors.error : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// Pill segmented control.
class Segmented<T> extends StatelessWidget {
  final Map<T, String> options;
  final T? value;
  final ValueChanged<T> onChanged;
  const Segmented({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: premiumSurface(context, radius: 18),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (final e in options.entries)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: e.key == value,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(e.key),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      alignment: Alignment.center,
                      constraints: const BoxConstraints(minHeight: 44),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: colors.onSurface.withValues(
                          alpha: e.key == value ? 1 : 0,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          e.value,
                          style: type(
                            14,
                            color: e.key == value
                                ? colors.surface
                                : colors.onSurfaceVariant,
                            weight: e.key == value
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class MenuItem {
  final IconData icon;
  final String title;
  final String? detail;
  final VoidCallback onTap;
  const MenuItem(this.icon, this.title, this.onTap, {this.detail});
}

/// Grouped list without divider clutter.
class MenuGroup extends StatelessWidget {
  final List<MenuItem> items;
  const MenuGroup(this.items, {super.key});
  @override
  Widget build(BuildContext context) => SoftCard(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Column(
      children: [
        for (final m in items)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            minTileHeight: 58,
            leading: Icon(
              m.icon,
              size: 22,
              color: Theme.of(context).colorScheme.onSurface,
            ),
            title: Text(m.title, style: type(15)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (m.detail != null)
                  Text(m.detail!, style: type(13, color: mutedOf(context))),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: mutedOf(context),
                ),
              ],
            ),
            onTap: m.onTap,
          ),
      ],
    ),
  );
}

/// Tappable columns. [labels] under each bar.
class Bars extends StatelessWidget {
  final List<double> values;
  final List<String> labels;
  final int? selected;
  final ValueChanged<int>? onSelect;
  final String Function(int)? semantic;
  final double height;
  const Bars({
    super.key,
    required this.values,
    required this.labels,
    this.selected,
    this.onSelect,
    this.semantic,
    this.height = 96,
  });
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final max = values.fold(0.0, (a, b) => a > b ? a : b);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < values.length; i++)
          Expanded(
            child: Semantics(
              button: onSelect != null,
              selected: selected == i,
              label: semantic?.call(i) ?? labels[i],
              excludeSemantics: true,
              onTap: onSelect == null ? null : () => onSelect!(i),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onSelect == null ? null : () => onSelect!(i),
                child: Column(
                  children: [
                    SizedBox(
                      height: height,
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          width: 18,
                          height: max == 0
                              ? 4
                              : 4 + values[i] / max * (height - 4),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(9),
                            gradient: values[i] == 0
                                ? null
                                : LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      for (final a in [1.0, .45])
                                        colors.primary.withValues(
                                          alpha:
                                              a *
                                              (selected == null || selected == i
                                                  ? 1
                                                  : .4),
                                        ),
                                    ],
                                  ),
                            color: values[i] == 0
                                ? colors.surfaceContainerHigh
                                : null,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      labels[i],
                      maxLines: 1,
                      style: type(
                        11,
                        color: selected == i
                            ? colors.onSurface
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
