// ignore_for_file: avoid_print
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:xingyue_app/models/app_state.dart';
import 'package:xingyue_app/api/geely_client.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const MaterialApp(
      home: Scaffold(body: Center(child: Text('正在同步账号与车辆资料'))),
    ),
  );
  final state = AppState(GeelyClient());
  await state.initialize();
  if (!state.loggedIn) {
    print('PROFILEPROBE: login_required');
    return;
  }
  for (final e in state.status.entries) {
    if (e.value is Map) {
      final m = e.value as Map;
      final keys = m.keys
          .where(
            (k) => RegExp(
              'tyre|tire|pressure',
              caseSensitive: false,
            ).hasMatch('$k'),
          )
          .toList();
      if (keys.isNotEmpty) {
        print(
          'PROFILEPROBE: tire ${jsonEncode({
            'group': e.key,
            'data': {for (final k in keys) k: m[k]},
          })}',
        );
      }
    }
  }
  final r = await state.client.vehicle(
    'GET',
    '/ms-user-manager/api/v1.0/user/get/user/info?phone=${Uri.encodeQueryComponent(state.phone)}',
    car: {...state.selected!, 'tspHost': 'https://gric-api.geely.com'},
  );
  print(
    'PROFILEPROBE: ${jsonEncode({'code': r['code'], 'keys': r['data'] is Map ? (r['data'] as Map).keys.toList() : []})}',
  );
  if (r['data'] is Map) {
    for (final e in (r['data'] as Map).entries) {
      if (e.value is Map) {
        print(
          'PROFILEPROBE: nested ${e.key} ${(e.value as Map).keys.toList()}',
        );
      }
    }
  }
}
