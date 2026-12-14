// Explicit opt-in only. This test operates the owner's physical vehicle.
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xingyue_app/api/geely_client.dart';
import 'package:xingyue_app/main.dart';
import 'package:xingyue_app/models/app_state.dart';
import 'package:xingyue_app/models/control_command.dart';
import 'package:xingyue_app/ui/control_pages.dart';
import 'package:xingyue_app/ui/feedback.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'authorized real vehicle asynchronous command results',
    (tester) async {
      const authorized = bool.fromEnvironment('LIVE_VEHICLE_CONTROL');
      if (!authorized) return;
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
      final state = AppState(GeelyClient());
      await state.initialize();
      await tester.pumpWidget(XingyueApp(state: state));
      await tester.pump();
      if (!state.loggedIn) {
        debugPrint('LIVE_CONTROL waiting_for_login_no_commands_sent');
      }
      final loginWait = Stopwatch()..start();
      while ((!state.loggedIn || state.selected == null || state.busy) &&
          loginWait.elapsed < const Duration(minutes: 5)) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(
        state.loggedIn,
        true,
        reason: 'Use the existing owner session only',
      );
      expect(state.selected?['ownerFlag'], true);
      expect(double.tryParse('${state.status['basic']?['speed']}'), 0);
      expect(
        state.cached,
        false,
        reason: 'Require a freshly fetched vehicle report',
      );
      expect(
        state.error,
        isNull,
        reason: 'Do not submit controls after a failed status refresh',
      );
      await state.loadCapabilities();
      debugPrint(
        'LIVE_CONTROL_PREFLIGHT ${jsonEncode({
          'loggedIn': state.loggedIn,
          'owner': state.selected?['ownerFlag'],
          'speed': state.status['basic']?['speed'],
          'capabilityReady': state.capability.isNotEmpty,
          'protocol': {
            for (final key in ['tspPlatform', 'tspFramework', 'geea']) key: state.selected?[key],
          },
          'environmentService': ControlCommand.climate(true, 22, 15).bodyForVehicle(state.selected!)['serviceId'],
          'cached': state.cached,
          'error': state.error,
        })}',
      );
      expect(state.loggedIn, true);
      expect(state.selected?['ownerFlag'], true);
      await tester.pump();
      final vin = state.vin;
      final results = <Map<String, dynamic>>[];
      final commands = [
        ControlCommand.find('light-flash'),
        ControlCommand.climate(false, 22, 15),
        ControlCommand.lock(true),
        ControlCommand.lock(false),
        ControlCommand.lock(true),
        ControlCommand.find('horn'),
        ControlCommand.find('horn-light-flash'),
        for (final target in [
          'ventilate',
          'window',
          'sunroof',
          'sunshade',
        ]) ...[
          ControlCommand.window(target, true),
          ControlCommand.window(
            target == 'ventilate' ? 'window' : target,
            false,
          ),
        ],
        ControlCommand.climate(true, 22, 15),
        ControlCommand.climate(false, 22, 15),
        ControlCommand.climatePreset(cool: true),
        ControlCommand.climate(false, 22, 15),
        ControlCommand.climatePreset(cool: false),
        ControlCommand.climate(false, 22, 15),
        for (final target in ['SH.11', 'SH.19', 'SV.11']) ...[
          for (final level in [1, 2, 3, 0]) ControlCommand.seat(target, level),
        ],
        ControlCommand.ventilation(true),
        ControlCommand.ventilation(false),
      ];
      Future<void> execute(
        ControlCommand command, {
        bool cleanup = false,
      }) async {
        if (!state.supported(command.capabilities)) {
          results.add({
            'id': command.id,
            'stage': '能力未开放，跳过',
            'cleanup': cleanup,
          });
          return;
        }
        expect(state.vin, vin);
        expect(state.isDriving, false);
        final before = state.garage
            .records('commands', vin)
            .map((r) => r['id'])
            .toSet();
        final sw = Stopwatch()..start();
        var ended = false;
        final pending = runControl(
          stateNavigator(state).currentState!.overlay!.context,
          state,
          command,
          confirmed: true,
        ).whenComplete(() => ended = true);
        while (!ended && sw.elapsed < const Duration(seconds: 85)) {
          await tester.pump(const Duration(milliseconds: 200));
          final confirm = find.text('确认');
          if (find.text('确认${command.title}？').evaluate().isNotEmpty &&
              confirm.evaluate().isNotEmpty) {
            await tester.tap(confirm);
          }
        }
        await pending.timeout(const Duration(seconds: 2));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        final record = state.garage
            .records('commands', vin)
            .where((r) => !before.contains(r['id']))
            .firstOrNull;
        final row = {
          'id': command.id,
          'title': command.title,
          'stage': record?['stage'] ?? '未下发',
          'detail': record?['detail'],
          'resultStatus': record?['resultStatus'],
          'descriptionCode': record?['descriptionCode'],
          'elapsedMs': sw.elapsedMilliseconds,
          'cleanup': cleanup,
        };
        results.add(row);
        (binding.reportData ??= {})['commands'] = results;
        debugPrint('LIVE_CONTROL ${jsonEncode(row)}');
        TopNotice.clear();
        if (!cleanup) {
          expect(
            ['执行成功', '执行失败'],
            contains(row['stage']),
            reason: 'A missing result must not count as success',
          );
        }
      }

      try {
        final selected = const bool.fromEnvironment('LIVE_ENVIRONMENT_ONLY')
            ? [
                ControlCommand.lock(true),
                ...commands.where((c) => c.body['serviceId'] == 'ZAF'),
              ]
            : commands;
        for (final command in selected) {
          await execute(command);
        }
      } finally {
        // End in the agreed closed/locked state, including after a failed check.
        if (state.loggedIn && state.vin == vin && !state.isDriving) {
          for (final command in [
            ControlCommand.climate(false, 22, 15),
            ControlCommand.window('window', false),
            ControlCommand.window('sunroof', false),
            ControlCommand.window('sunshade', false),
            for (final target in ['SH.11', 'SH.19', 'SV.11'])
              ControlCommand.seat(target, 0),
            ControlCommand.ventilation(false),
            ControlCommand.lock(true),
          ]) {
            await execute(command, cleanup: true);
          }
        }
        (binding.reportData ??= {})['commands'] = results;
        TopNotice.clear();
        await tester.pumpWidget(const SizedBox());
      }
    },
    skip: !const bool.fromEnvironment('LIVE_VEHICLE_CONTROL'),
    timeout: const Timeout(Duration(minutes: 30)),
  );
}
