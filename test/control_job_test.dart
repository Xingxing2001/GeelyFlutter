import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:xingyue_app/api/geely_client.dart';
import 'package:xingyue_app/models/control_command.dart';
import 'package:xingyue_app/models/garage_store.dart';
import 'package:xingyue_app/services/control_service.dart';

class ResultClient extends GeelyClient {
  int posts = 0, reads = 0;
  final Future<Json> Function(int) query;
  ResultClient(this.query) {
    session = {'account': {}};
  }
  @override
  Future<Json> vehicle(
    String method,
    String path, {
    Json? car,
    Json? payload,
    Map<String, String>? extraHeaders,
  }) async {
    if (method == 'POST') {
      posts++;
      return {
        'code': 0,
        'data': {'sessionId': 'one-command', 'expressControl': false},
      };
    }
    return {'code': 0, 'data': await query(++reads)};
  }
}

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
                      'status': polls == 1 ? 3 : 1,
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
      expect(CommandJob.successful(1), true);
      expect(CommandJob.successful(3), false);
      expect(CommandJob.failed(4), false);
      expect(CommandJob.failed(5), false);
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
      pollDelay: const Duration(milliseconds: 1),
      timeout: const Duration(milliseconds: 15),
    );
    await job.start();
    expect(posts, 1);
    expect(job.stage, '结果待确认');
    expect(store.records('commands', 'TEST').single['stage'], '结果待确认');
    client.dispose();
  });
  test(
    'temporary query failure retries reads, pending 3/4/5 never completes the command',
    () async {
      final client = ResultClient((i) async {
        if (i == 1) throw Exception('connection interrupted');
        return {
          'status': {2: 3, 3: 4, 4: 5}[i] ?? '1',
          'description': '车辆已确认',
        };
      });
      final store = GarageStore(const FlutterSecureStorage());
      final job = CommandJob(
        client: client,
        store: store,
        car: {'vin': 'TEST'},
        command: ControlCommand.lock(true),
        pollDelay: Duration.zero,
      );
      await Future.wait([job.start(), job.start()]);
      expect(client.posts, 1);
      expect(client.reads, 5);
      expect(job.stage, '执行成功');
      expect(job.expressControl, false);
      expect(store.records('commands', 'TEST').single['stage'], '执行成功');
      client.dispose();
    },
  );
  test(
    'official failure 2 preserves the reason instead of reporting success',
    () async {
      final client = ResultClient(
        (_) async => {'status': '2', 'description': '车辆条件不满足'},
      );
      final job = CommandJob(
        client: client,
        store: GarageStore(const FlutterSecureStorage()),
        car: {'vin': 'TEST'},
        command: ControlCommand.lock(true),
        pollDelay: Duration.zero,
      );
      await job.start();
      expect(job.stage, '执行失败');
      expect(job.detail, '车辆条件不满足');
      expect(client.posts, 1);
      client.dispose();
    },
  );
  test('a late success after switching account is discarded', () async {
    var current = true;
    final client = ResultClient((_) async {
      current = false;
      return {'status': 1};
    });
    final store = GarageStore(const FlutterSecureStorage());
    final job = CommandJob(
      client: client,
      store: store,
      car: {'vin': 'TEST'},
      command: ControlCommand.lock(true),
      stillValid: () => current,
      pollDelay: Duration.zero,
    );
    await job.start();
    expect(job.stage, isNot('执行成功'));
    expect(store.records('commands', 'TEST').single['stage'], isNot('执行成功'));
    expect(client.posts, 1);
    client.dispose();
  });
  test(
    'after a suspended or timed out read, reconcile once without resubmitting',
    () async {
      final client = ResultClient((read) async {
        if (read == 1) {
          await Future<void>.delayed(const Duration(milliseconds: 30));
          return {'status': 0};
        }
        return {'status': 1};
      });
      final job = CommandJob(
        client: client,
        store: GarageStore(const FlutterSecureStorage()),
        car: {'vin': 'TEST'},
        command: ControlCommand.find('light-flash'),
        pollDelay: const Duration(milliseconds: 1),
        timeout: const Duration(milliseconds: 10),
      );
      await job.start();
      expect(client.posts, 1);
      expect(client.reads, 2);
      expect(job.stage, '执行成功');
      client.dispose();
    },
  );
}
