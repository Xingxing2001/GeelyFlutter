import '../api/features.dart';
import '../api/geely_client.dart';

class ControlCommand {
  final String id, title, description;
  final Json body;
  final List<String> capabilities;
  final bool closes;
  const ControlCommand(
    this.id,
    this.title,
    this.description,
    this.body,
    this.capabilities, {
    this.closes = false,
  });

  /// Official TSP v2 environment controls use RCE/RCC. C_ZAF capability
  /// names describe features; they do not select the wire service identifier.
  static bool usesTspV2Environment(Json car) {
    final framework = int.tryParse('${car['tspFramework'] ?? 0}') ?? 0;
    final platform = framework != 0
        ? framework
        : int.tryParse('${car['tspPlatform']}');
    return platform == 2 &&
        const ['2.0', '3.0', '4.0'].contains('${car['geea']}');
  }

  Json bodyForVehicle(Json car) {
    if (body['serviceId'] != 'ZAF' || !usesTspV2Environment(car)) return body;
    final parameters = <String, dynamic>{
      for (final p in body['setting']['serviceParameters'] as List)
        '${p['key']}': p['value'],
    };
    Json request(
      String service,
      bool on,
      Map<String, dynamic> values, {
      int? minutes,
    }) {
      final value = commandBody(service, on ? 'start' : 'stop', values);
      if (minutes != null) {
        value['setting'] = <String, dynamic>{
          ...value['setting'],
          'operationScheduling': {'duration': minutes.clamp(1, 60) * 6},
        };
      }
      return value;
    }

    if (parameters.containsKey('AC')) {
      final on = parameters['AC'] == true;
      return request('RCE', on, {
        'rce.conditioner': '1',
        if (on) 'rce.temp': '${parameters['AC.temp']}',
      }, minutes: on ? parameters['AC.duration'] as int : null);
    }
    for (final target in ['SH.11', 'SH.19', 'SV.11']) {
      if (!parameters.containsKey(target)) continue;
      final on = parameters[target] == true;
      final heat = target.startsWith('SH.');
      return request('RCE', on, {
        'rce.conditioner': heat ? '3' : '4',
        'rce.level': on ? '${parameters['$target.level']}' : '0',
        heat ? 'rce.heat' : 'rce.ventilation': target.endsWith('.19')
            ? 'front-right'
            : 'front-left',
      }, minutes: parameters['$target.duration'] as int? ?? 15);
    }
    if (parameters.containsKey('CV')) {
      final on = parameters['CV'] == true;
      return request('RCC', on, {
        'rcc.conditioner': '50',
        'rcc.ventilation': '0',
      }, minutes: on ? parameters['CV.duration'] as int : null);
    }
    return body;
  }

  static ControlCommand lock(bool lock) => ControlCommand(
    lock ? 'lock' : 'unlock',
    lock ? '锁定车门' : '解锁车门',
    lock ? '确认车辆周围安全并锁定全部车门。' : '将解锁这台车的车门，请确认车辆处于安全位置。',
    commandBody(lock ? 'RDL' : 'RDU', 'start', {'door': 'all'}),
    const ['C_RDU_2_2', 'C_RDU_2_3'],
    closes: lock,
  );
  static ControlCommand find(String type) => ControlCommand(
    'find_$type',
    {
          'horn': '鸣笛寻车',
          'light-flash': '闪灯寻车',
          'horn-light-flash': '鸣笛并闪灯',
        }[type] ??
        '寻车',
    '将向车辆发送寻车指令，请注意周围环境。',
    commandBody('RHL', '', {'rhl': type}),
    const ['C_RHL_1', 'C_RHL_2', 'C_RHL_3'],
  );
  static ControlCommand window(String target, bool open) => ControlCommand(
    '${target}_$open',
    '${open ? '打开' : '关闭'}${{'window': '车窗', 'sunroof': '天窗', 'sunshade': '遮阳帘', 'ventilate': '通风缝隙'}[target] ?? target}',
    '车辆将进行开合动作，请确认附近无人或物体阻挡。',
    commandBody('RWS', open ? 'start' : 'stop', {'target': target}),
    target == 'sunroof'
        ? const ['C_RWS_4']
        : target == 'sunshade'
        ? const ['C_RWS_3']
        : const ['C_RWS_1', 'C_RWS_2'],
    closes: !open,
  );
  static ControlCommand climate(bool on, double temp, int duration) =>
      ControlCommand(
        'climate_$on',
        on ? '开启空调' : '关闭空调',
        on ? '目标 ${temp.toStringAsFixed(1)} °C，持续 $duration 分钟。' : '将关闭车辆空调。',
        commandBody('ZAF', '', {
          'AC': on,
          if (on) 'AC.temp': temp.toStringAsFixed(1),
          if (on) 'AC.duration': duration,
        }),
        const ['C_ZAF_1'],
      );
  static ControlCommand climatePreset({required bool cool}) {
    final base = climate(true, cool ? 15.5 : 28.5, 15);
    return ControlCommand(
      cool ? 'climate_cool' : 'climate_heat',
      cool ? '一键强冷' : '一键强热',
      base.description,
      base.body,
      base.capabilities,
    );
  }

  static ControlCommand seat(String target, int level) => ControlCommand(
    'seat_${target}_$level',
    '${{'SH.11': '主驾加热', 'SH.19': '副驾加热', 'SV.11': '主驾通风'}[target]}${level == 0 ? '关闭' : ' $level 挡'}',
    '操作将下发到车辆，状态更新可能稍有延迟。',
    commandBody('ZAF', '', {
      target: level > 0,
      if (level > 0) '$target.level': '$level',
      if (level > 0) '$target.duration': 15,
    }),
    const ['C_ZAF_1'],
  );
  static ControlCommand ventilation(bool on) => ControlCommand(
    'ventilate_$on',
    on ? '开启座舱通风' : '关闭座舱通风',
    '将调整座舱通风。',
    commandBody('ZAF', '', {'CV': on, if (on) 'CV.duration': 1}),
    const ['C_ZAF_1'],
  );
}
