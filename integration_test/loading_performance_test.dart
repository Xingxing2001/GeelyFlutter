import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:xingyue_app/ui/cabin_assets.dart';
import 'package:xingyue_app/ui/amap_view.dart';
import 'package:xingyue_app/ui/design.dart';
import 'package:xingyue_app/models/geo.dart';
import 'package:xingyue_app/services/amap_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'measure native model decode and shared map loading without vehicle requests',
    (tester) async {
      await tester.pumpWidget(MaterialApp(home: const SizedBox()));
      final service = AmapService();
      await service.initialize();

      for (final entry in {
        'cockpit': cockpitModel,
        'seat': seatModel,
        'windows': windowsModel,
        'chassis': chassisModel,
      }.entries) {
        imageCache.clear();
        imageCache.clearLiveImages();
        for (final pass in ['cold', 'warm']) {
          final sw = Stopwatch()..start();
          final done = Completer<void>();
          final stream = entry.value.resolve(ImageConfiguration.empty);
          late ImageStreamListener listener;
          listener = ImageStreamListener(
            (info, synchronous) {
              debugPrint(
                'PERF model ${entry.key} $pass ${sw.elapsedMilliseconds}ms ${info.image.width}x${info.image.height}',
              );
              info.dispose();
              if (!done.isCompleted) done.complete();
            },
            onError: (Object e, StackTrace? st) {
              if (!done.isCompleted) done.completeError(e, st);
            },
          );
          stream.addListener(listener);
          await tester.runAsync(
            () => done.future.timeout(const Duration(seconds: 15)),
          );
          stream.removeListener(listener);
        }
      }
      final retained = CabinModelCache();
      await tester.runAsync(
        () => retained.warm(tester.element(find.byType(SizedBox).first)),
      );
      imageCache.clear();
      for (final entry in {
        'cockpit': cockpitModel,
        'seat': seatModel,
        'windows': windowsModel,
        'chassis': chassisModel,
      }.entries) {
        final sw = Stopwatch()..start();
        final done = Completer<void>();
        final stream = entry.value.resolve(ImageConfiguration.empty);
        final listener = ImageStreamListener((info, _) {
          info.dispose();
          if (!done.isCompleted) done.complete();
        });
        stream.addListener(listener);
        await tester.runAsync(() => done.future);
        debugPrint(
          'PERF retained ${entry.key} after-pressure ${sw.elapsedMilliseconds}ms',
        );
        stream.removeListener(listener);
      }
      retained.dispose();
      for (final pass in ['first', 'second']) {
        final sw = Stopwatch()..start();
        final key = GlobalKey<AmapViewState>();
        int? sdk;
        await tester.pumpWidget(
          MaterialApp(
            theme: appTheme(Brightness.light),
            home: Scaffold(
              body: AmapView(
                key: key,
                service: service,
                point: const GeoPoint(39.908, 116.397),
                onReady: (_) {
                  sdk = sw.elapsedMilliseconds;
                  debugPrint('PERF map $pass sdk ${sdk}ms');
                },
              ),
            ),
          ),
        );
        bool rendered = false;
        while (sw.elapsed < const Duration(seconds: 30)) {
          await tester.pump(const Duration(milliseconds: 100));
          if (key.currentState?.error != null) {
            debugPrint('PERF map $pass error ${key.currentState!.error}');
            break;
          }
          if (sdk != null) {
            try {
              final result = await key.currentState!.controller!
                  .runJavaScriptReturningResult('shown');
              rendered = result == true || result == 'true';
            } catch (_) {}
            if (rendered) break;
          }
        }
        debugPrint(
          'PERF map $pass rendered=$rendered total=${sw.elapsedMilliseconds}ms',
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 300));
      }
    },
  );
}
