import 'package:material_ui/material_ui.dart';
import '../models/app_state.dart';
import 'design.dart';
import 'app_background.dart';
export 'feedback.dart';
export 'kit.dart';

Future<T?> pushPage<T>(BuildContext c, Widget page) =>
    Navigator.of(c).push<T>(MaterialPageRoute(builder: (_) => page));

class AppPage extends StatelessWidget {
  final String title;
  final Widget child;
  final List<Widget>? actions;
  final Widget? bottom;
  const AppPage({
    super.key,
    required this.title,
    required this.child,
    this.actions,
    this.bottom,
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    appBar: AppBar(
      title: Text(title, style: type(19, weight: FontWeight.w600)),
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      surfaceTintColor: Colors.transparent,
      actions: actions,
    ),
    body: AppBackground(style: BackdropStyle.soft, child: child),
    bottomNavigationBar: bottom,
  );
}

/// Rounded icon tile shared by lists, grids and empty states.
class IconBadge extends StatelessWidget {
  final IconData icon;
  final double size;
  const IconBadge(this.icon, {super.key, this.size = 38});
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(size * .34),
    ),
    child: Icon(
      icon,
      size: size * .5,
      color: Theme.of(context).colorScheme.onSurface,
    ),
  );
}

class PageHeading extends StatelessWidget {
  final String title, subtitle;
  final Widget? trailing;
  const PageHeading(this.title, this.subtitle, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      22,
      MediaQuery.paddingOf(context).top + 18,
      18,
      18,
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: type(30, weight: FontWeight.w600)),
              if (subtitle.isNotEmpty) ...[
                const SizedBox(height: 7),
                Text(subtitle, style: type(13, color: mutedOf(context))),
              ],
            ],
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class EmptyView extends StatelessWidget {
  final String title, detail;
  final IconData icon;
  final VoidCallback? onRetry;
  final String button;
  const EmptyView(
    this.title,
    this.detail, {
    super.key,
    this.icon = Icons.inbox_outlined,
    this.onRetry,
    this.button = '重试',
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(28),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(width: double.infinity, height: 26),
        IconBadge(icon, size: 76),
        const SizedBox(height: 18),
        Text(title, style: type(18, weight: FontWeight.w500)),
        const SizedBox(height: 9),
        Text(
          detail,
          textAlign: TextAlign.center,
          style: type(13, color: mutedOf(context)),
        ),
        if (onRetry != null) ...[
          const SizedBox(height: 20),
          OutlinedButton(onPressed: onRetry, child: Text(button)),
        ],
      ],
    ),
  );
}

class InfoBanner extends StatelessWidget {
  final String text;
  final IconData icon;
  const InfoBanner(
    this.text, {
    super.key,
    this.icon = Icons.info_outline_rounded,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(13),
    decoration: premiumSurface(context, radius: 16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: type(12, color: mutedOf(context))),
        ),
      ],
    ),
  );
}

class InfoRow extends StatelessWidget {
  final String label, value;
  final IconData? icon;
  const InfoRow(this.label, this.value, {super.key, this.icon});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      children: [
        if (icon != null) ...[Icon(icon, size: 17), const SizedBox(width: 10)],
        Expanded(
          flex: 2,
          child: Text(label, style: type(13, color: mutedOf(context))),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 3,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: type(14, weight: FontWeight.w500),
          ),
        ),
      ],
    ),
  );
}

class StateView extends StatelessWidget {
  final AppState state;
  final Widget Function(BuildContext) builder;
  const StateView({super.key, required this.state, required this.builder});
  @override
  Widget build(BuildContext c) =>
      ListenableBuilder(listenable: state, builder: (c, _) => builder(c));
}

class AsyncPanel extends StatefulWidget {
  final Future<Widget> Function() load;
  final String empty;
  const AsyncPanel({super.key, required this.load, this.empty = '暂无数据'});
  @override
  State<AsyncPanel> createState() => _AsyncPanelState();
}

class _AsyncPanelState extends State<AsyncPanel> {
  late Future<Widget> future;
  @override
  void initState() {
    super.initState();
    future = widget.load();
  }

  @override
  Widget build(BuildContext c) => FutureBuilder<Widget>(
    future: future,
    builder: (c, s) {
      if (s.connectionState != ConnectionState.done) {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(35),
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      }
      if (s.hasError) {
        return EmptyView(
          '暂时无法获取数据',
          '${s.error}',
          onRetry: () => setState(() => future = widget.load()),
        );
      }
      return s.data ?? EmptyView(widget.empty, '稍后再来看看');
    },
  );
}

String displayTime(dynamic raw) {
  if (raw == null || '$raw'.isEmpty) {
    return '时间未知';
  }
  final n = int.tryParse('$raw');
  final date = n == null
      ? DateTime.tryParse('$raw')
      : DateTime.fromMillisecondsSinceEpoch(n < 100000000000 ? n * 1000 : n);
  if (date == null) {
    return '$raw';
  }
  final d = date.toLocal();
  String p(int n) => '$n'.padLeft(2, '0');
  return '${d.year}-${p(d.month)}-${p(d.day)} ${p(d.hour)}:${p(d.minute)}';
}
