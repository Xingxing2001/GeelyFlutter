import 'dart:async';
import 'package:material_ui/material_ui.dart';

// Shared decode keys keep preloading and page rendering in the same cache.
const cockpitModel = ResizeImage(
  AssetImage('assets/images/cabin/cockpit-model.webp'),
  width: 1100,
);
const seatModel = ResizeImage(
  AssetImage('assets/images/cabin/seat-model.webp'),
  width: 1000,
);

const windowsModel = ResizeImage(
  AssetImage('assets/images/cabin/windows-model.webp'),
  width: 900,
);

const chassisModel = ResizeImage(
  AssetImage('assets/images/cabin/chassis-model.webp'),
  width: 900,
);

/// Keep only the four shared cabin decodes live for the lifetime of the app.
/// Flutter may evict ordinary precache entries when a WebView causes pressure.
class CabinModelCache {
  final List<({ImageStream stream, ImageStreamListener listener})> _pins = [];
  Future<void>? _loading;
  bool _disposed = false;
  Completer<void>? _pending;
  Future<void> warm(BuildContext context) =>
      _loading ??= _load(createLocalImageConfiguration(context));
  Future<void> _load(ImageConfiguration configuration) async {
    for (final provider in [
      cockpitModel,
      seatModel,
      windowsModel,
      chassisModel,
    ]) {
      if (_disposed) return;
      final ready = Completer<void>();
      _pending = ready;
      final stream = provider.resolve(configuration);
      final listener = ImageStreamListener(
        (info, _) {
          info.dispose();
          if (!ready.isCompleted) ready.complete();
        },
        onError: (Object error, StackTrace? trace) {
          if (!ready.isCompleted) ready.complete();
        },
      );
      _pins.add((stream: stream, listener: listener));
      stream.addListener(listener);
      await ready.future;
      _pending = null;
    }
  }

  void dispose() {
    _disposed = true;
    if (_pending?.isCompleted == false) _pending!.complete();
    for (final pin in _pins) {
      pin.stream.removeListener(pin.listener);
    }
    _pins.clear();
  }
}
