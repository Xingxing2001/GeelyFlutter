import 'package:material_ui/material_ui.dart';
import '../models/control_command.dart';
import 'feedback.dart';
export 'feedback.dart' show TopNotice;

Future<bool> confirmVehicleControl(
  BuildContext context,
  ControlCommand command, {
  required String vehicle,
  required String plate,
  Listenable? changes,
  bool Function()? stillValid,
}) async {
  if (stillValid != null && !stillValid()) {
    return false;
  }
  final route = DialogRoute<bool>(
    context: context,
    builder: (dialog) => AppDialog(
      title: '确认${command.title}？',
      message: [
        '$vehicle  $plate',
        if (command.id.startsWith('climate') && command.id != 'climate_false')
          command.description,
      ].join('\n'),
      cancel: '取消',
      action: '确认',
      onCancel: () => Navigator.pop(dialog, false),
      onAction: () => Navigator.pop(dialog, true),
    ),
  );
  void checkValidity() {
    if (stillValid != null && !stillValid()) {
      final nav = route.navigator;
      if (nav != null && nav.mounted && route.isActive) {
        nav.removeRoute(route, false);
      }
    }
  }

  changes?.addListener(checkValidity);
  try {
    return await Navigator.of(context, rootNavigator: true).push(route) ??
        false;
  } finally {
    changes?.removeListener(checkValidity);
  }
}
