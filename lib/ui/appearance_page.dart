import 'package:material_ui/material_ui.dart';
import '../models/appearance_store.dart';
import 'components.dart';

class AppearancePage extends StatelessWidget {
  final AppearanceStore store;
  const AppearancePage({super.key, required this.store});

  Future<void> change(BuildContext context, ThemeMode mode) async {
    try {
      await store.setMode(mode);
    } catch (_) {
      if (context.mounted) toast(context, '设置未保存，请重试', success: false);
    }
  }

  @override
  Widget build(BuildContext context) => AppPage(
    title: '显示模式',
    child: ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final colors = Theme.of(context).colorScheme;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
          children: [
            Material(
              color: colors.surfaceContainer,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final mode in ThemeMode.values) ...[
                    if (mode != ThemeMode.system)
                      Divider(
                        height: 1,
                        indent: 58,
                        color: colors.outlineVariant,
                      ),
                    ListTile(
                      enabled: !store.busy,
                      minVerticalPadding: 15,
                      leading: Icon(switch (mode) {
                        ThemeMode.system => Icons.brightness_auto_outlined,
                        ThemeMode.light => Icons.light_mode_outlined,
                        ThemeMode.dark => Icons.dark_mode_outlined,
                      }, color: colors.onSurfaceVariant),
                      title: Text(
                        AppearanceStore.label(mode),
                        style: TextStyle(color: colors.onSurface, fontSize: 16),
                      ),
                      trailing: Icon(
                        store.mode == mode
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_unchecked_rounded,
                        color: store.mode == mode
                            ? colors.primary
                            : colors.onSurfaceVariant,
                        size: 23,
                      ),
                      selected: store.mode == mode,
                      selectedTileColor: Colors.transparent,
                      onTap: () => change(context, mode),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}
