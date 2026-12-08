// ignore_for_file: avoid_print
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:xingyue_app/models/app_state.dart';
import 'package:xingyue_app/api/geely_client.dart';
import 'package:xingyue_app/api/features.dart';
import 'package:xingyue_app/models/driving_log.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const MaterialApp(
      home: Scaffold(body: Center(child: Text('正在检查行车日志'))),
    ),
  );
  final state = AppState(GeelyClient());
  await state.initialize();
  if (!state.loggedIn || state.selected == null) {
    print('LOGPROBE: login_required');
    return;
  }
  final car = state.selected!;
  final list=await state.client.drivingLogs(car);
  final trip=normalizeDrivingLog(objectList(list).first);
  final raw=await state.client.drivingTrack(car,trip);
  final rows=objectList(raw);
  print('LOGPROBE5: adapter ${jsonEncode({'rawCount':rows.length,'normalizedCount':normalizeLogPoints(raw).length,'inlineCount':(trip['points'] as List).length})}');
  if(rows.isNotEmpty){final p=rows.first;print('LOGPROBE5: point ${jsonEncode({'latDegrees':(p['latitude'] as num).abs()<=90,'lonDegrees':(p['longitude'] as num).abs()<=180,'latDiv1m':((p['latitude'] as num)/1000000).toStringAsFixed(1),'lonDiv1m':((p['longitude'] as num)/1000000).toStringAsFixed(1),'latDiv3600k':((p['latitude'] as num)/3600000).toStringAsFixed(1),'lonDiv3600k':((p['longitude'] as num)/3600000).toStringAsFixed(1)})}');}
  try{final names=await drivingAddresses(state.amap,trip);print('LOGPROBE5: names ${names.keys.toList()}');}catch(e){print('LOGPROBE5: addressError $e');}
  print('LOGPROBE: done');
}
