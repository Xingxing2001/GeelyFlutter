import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:xingyue_app/api/geely_client.dart';
import 'package:xingyue_app/models/control_command.dart';
import 'package:xingyue_app/models/garage_store.dart';
import 'package:xingyue_app/services/control_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'command is submitted once, send acknowledgement is not execution success, final result persists',
    () async {
      var posts = 0, polls = 0;
      final client =
          GeelyClient(
              transport: MockClient((r) async {
                if (r.method == 'POST') {
                  posts++;
                  return http.Response(
                    '{"code":"0","data":{"sessionId":"test-id"}}',
                    200,
                  );
                }
                polls++;
                return http.Response(
                  jsonEncode({
                    'code': '0',
                    'data': {
                      'status': polls == 1 ? 1 : 3,
                      'description': 'test',
                    },
                  }),
                  200,
                );
              }),
            )
            ..config = {
              'vehicleHeaders': <String, String>{},
              'vehicleSecret': 'test',
              'vehicleEncryptKey': '0123456789abcdef',
              'vehicleEncryptIv': 'abcdef0123456789',
            }
            ..session = {
              'account': {},
              'vehicle': {'accessToken': 'test'},
            };
      final store = GarageStore(const FlutterSecureStorage());
      final job = CommandJob(
        client: client,
        store: store,
        car: {
          'vin': 'TEST',
          'seriesCode': 'TEST',
          'brandCode': 'GEELY',
          'tenantId': 'GEELY',
          'tspPlatform': 2,
          'tspHost': 'https://gric-hf-api.geely.com',
        },
        command: ControlCommand.find('light-flash'),
        pollDelay: Duration.zero,
      );
      final stages = <String>[];
      job.addListener(() => stages.add(job.stage));
      await job.start();
      expect(posts, 1);
      expect(polls, 2);
      expect(stages.where((e) => e == '执行成功').length, 1);
      expect(store.records('commands', 'TEST').single['stage'], '执行成功');
      expect(CommandJob.successful(1), false);
      expect(CommandJob.failed(2), true);
      client.dispose();
    },
  );
  test('unknown result never becomes success and is not resubmitted', () async {
    var posts = 0;
    final client =
        GeelyClient(
            transport: MockClient((r) async {
              if (r.method == 'POST') {
                posts++;
                return http.Response(
                  '{"code":"0","data":{"sessionId":"test-id"}}',
                  200,
                );
              }
              throw Exception('offline');
            }),
          )
          ..config = {
            'vehicleHeaders': <String, String>{},
            'vehicleSecret': 'test',
            'vehicleEncryptKey': '0123456789abcdef',
            'vehicleEncryptIv': 'abcdef0123456789',
          }
          ..session = {
            'account': {},
            'vehicle': {'accessToken': 'test'},
          };
    final store = GarageStore(const FlutterSecureStorage());
    final job = CommandJob(
      client: client,
      store: store,
      car: {
        'vin': 'TEST',
        'seriesCode': 'TEST',
        'tspHost': 'https://gric-hf-api.geely.com',
      },
      command: ControlCommand.lock(true),
      pollDelay: Duration.zero,
    );
    await job.start();
    expect(posts, 1);
    expect(job.stage, '结果待确认');
    expect(store.records('commands', 'TEST').single['stage'], '结果待确认');
    client.dispose();
  });
}
