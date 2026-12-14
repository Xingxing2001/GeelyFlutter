import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingyue_app/models/control_command.dart';

const tspV2 = {'tspPlatform': 2, 'tspFramework': 0, 'geea': '2.0'};
Map<String, dynamic> parameters(Map<String, dynamic> body) => {
  for (final p in body['setting']['serviceParameters'])
    '${p['key']}': p['value'],
};

void main() {
  test(
    'TSP framework and GEEA version select the official environment protocol',
    () {
      expect(ControlCommand.usesTspV2Environment(tspV2), true);
      expect(
        ControlCommand.usesTspV2Environment({...tspV2, 'geea': '3.0'}),
        true,
      );
      expect(
        ControlCommand.usesTspV2Environment({...tspV2, 'geea': '4.0'}),
        true,
      );
      expect(
        ControlCommand.usesTspV2Environment({...tspV2, 'geea': '1.0'}),
        false,
      );
      expect(ControlCommand.usesTspV2Environment({'tspPlatform': 2}), false);
      expect(
        ControlCommand.usesTspV2Environment({...tspV2, 'tspFramework': 3}),
        false,
      );
      expect(
        ControlCommand.usesTspV2Environment({
          ...tspV2,
          'tspFramework': 2,
          'tspPlatform': 3,
        }),
        true,
      );
    },
  );
  test(
    'TSP v2 climate uses RCE string parameters and six duration units per minute',
    () {
      final command = ControlCommand.climate(true, 22.5, 15);
      final original = jsonEncode(command.body);
      final body = command.bodyForVehicle(tspV2);
      expect(body['serviceId'], 'RCE');
      expect(body['command'], 'start');
      expect(parameters(body), {'rce.conditioner': '1', 'rce.temp': '22.5'});
      expect(body['setting']['operationScheduling'], {'duration': 90});
      final stop = ControlCommand.climate(false, 22, 15).bodyForVehicle(tspV2);
      expect(stop['command'], 'stop');
      expect(parameters(stop), {'rce.conditioner': '1'});
      expect(stop['setting'].containsKey('operationScheduling'), false);
      expect(jsonEncode(command.body), original);
    },
  );
  test(
    'seat levels and positions match official RCE heating and ventilation',
    () {
      for (final target in ['SH.11', 'SH.19', 'SV.11']) {
        for (final level in [0, 1, 2, 3]) {
          final body = ControlCommand.seat(target, level).bodyForVehicle(tspV2);
          final heat = target.startsWith('SH.');
          expect(body['serviceId'], 'RCE');
          expect(body['command'], level == 0 ? 'stop' : 'start');
          expect(parameters(body), {
            'rce.conditioner': heat ? '3' : '4',
            'rce.level': '$level',
            heat ? 'rce.heat' : 'rce.ventilation': target == 'SH.19'
                ? 'front-right'
                : 'front-left',
          });
          expect(body['setting']['operationScheduling'], {'duration': 90});
        }
      }
    },
  );
  test('TSP v2 cabin ventilation uses RCC with a bounded opening duration', () {
    final start = ControlCommand.ventilation(true).bodyForVehicle(tspV2);
    final stop = ControlCommand.ventilation(false).bodyForVehicle(tspV2);
    expect(start['serviceId'], 'RCC');
    expect(start['command'], 'start');
    expect(parameters(start), {
      'rcc.conditioner': '50',
      'rcc.ventilation': '0',
    });
    expect(start['setting']['operationScheduling'], {'duration': 6});
    expect(stop['command'], 'stop');
    expect(stop['setting'].containsKey('operationScheduling'), false);
  });
  test(
    'other vehicle protocols and non-environment operations retain their payloads',
    () {
      final command = ControlCommand.climate(true, 22, 15);
      for (final car in [
        {'geea': '1.0', 'tspPlatform': 2},
        {'geea': '2.0', 'tspPlatform': 3},
        <String, dynamic>{},
      ]) {
        expect(command.bodyForVehicle(car), same(command.body));
      }
      final lock = ControlCommand.lock(true);
      expect(lock.bodyForVehicle(tspV2), same(lock.body));
    },
  );
  test(
    'sunroof and sunshade use their respective official capability identifiers',
    () {
      expect(ControlCommand.window('sunroof', true).capabilities, ['C_RWS_4']);
      expect(ControlCommand.window('sunshade', true).capabilities, ['C_RWS_3']);
    },
  );
}
