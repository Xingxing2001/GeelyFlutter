import 'dart:convert';
import 'geely_client.dart';

extension FeatureClient on GeelyClient {
  Future<dynamic> feature(
    Json car,
    String path, {
    String method = 'GET',
    Json? body,
    Map<String, String>? headers,
  }) async {
    final r = await vehicle(
      method,
      path,
      car: car,
      payload: body,
      extraHeaders: headers,
    );
    check(r);
    return r['data'];
  }

  Future<Json> capabilities(Json car) async => Map<String, dynamic>.from(
    await feature(
      car,
      '/ms-vehicle-capability-set/api/app/v1/vehicle/capability/available',
      headers: {
        'x-vehicle-model': base64Encode(utf8.encode('${car['modelCode']}')),
      },
    ),
  );
  Future<Json> userProfile(Json car) async => Map<String, dynamic>.from(
    await feature(
      {...car, 'tspHost': 'https://gric-api.geely.com'},
      '/ms-user-manager/api/v1.0/user/get/user/info?phone=${Uri.encodeQueryComponent(phone)}',
    ),
  );
  Future<Json> vehicleDetails(Json car) async => Map<String, dynamic>.from(
    await feature(car, '/ms-vehicle-account/api/v1.0/vehicle-detail?os=1'),
  );
  Future<dynamic> ota(Json car) => feature(
    car,
    '/ms-ota-server/api/v1.0/ota/version/query?vin=${Uri.encodeQueryComponent(car['vin'])}',
  );
  Future<dynamic> messages(Json car, {int page = 1, int type = 0}) => feature(
    car,
    '/ms-app-message-center/api/v2.0/car/message/list',
    method: 'POST',
    body: {'msgType': type, 'pageNum': page, 'pageSize': 20},
  );
  Future<dynamic> shareList(
    Json car, {
    bool received = false,
    bool history = false,
  }) => feature(
    car,
    '/ms-tsp-user-vehicle/api/v1.0/vehicle-shares/${received
        ? 'share/accept-list'
        : history
        ? 'owner/share-histories'
        : 'owner/share-list'}?current=1&pageSize=50',
  );
  Future<dynamic> shareServices(Json car) =>
      feature(car, '/ms-tsp-user-vehicle/api/v1.0/vehicle-shares/services');
  Future<dynamic> shareDetail(Json car, String id) => feature(
    car,
    '/ms-tsp-user-vehicle/api/v1.0/vehicle-shares/details?shareId=${Uri.encodeQueryComponent(id)}',
  );
  Future<dynamic> updateShare(Json car, Json body) => feature(
    car,
    '/ms-tsp-user-vehicle/api/v2.0/vehicle-shares/update-auth',
    method: 'POST',
    body: body,
  );
  Future<dynamic> shareAction(Json car, String action, String id) => feature(
    car,
    '/ms-tsp-user-vehicle/api/v1.0/vehicle-shares/$action',
    method: 'POST',
    body: {'shareId': id},
  );
  Future<dynamic> createShare(Json car, Json body) => feature(
    car,
    '/ms-tsp-user-vehicle/api/v2.0/vehicle-shares/owner/share',
    method: 'POST',
    body: body,
  );
  Future<Json> submitControl(Json car, Json payload) async =>
      Map<String, dynamic>.from(
        await feature(
          car,
          '/ms-remote-control/api/v1.1/remoteControl/control',
          method: 'POST',
          body: payload,
        ),
      );
  Future<Json> controlResult(
    Json car,
    String id,
  ) async => Map<String, dynamic>.from(
    await feature(
      car,
      '/ms-remote-control/api/v1.0/remoteControl/queryProcessResult?sessionId=${Uri.encodeQueryComponent(id)}',
    ),
  );
  Future<dynamic> drivingLogs(
    Json car, {
    int page = 1,
    DateTime? from,
    DateTime? until,
  }) => feature(
    car,
    '/ms-vehicle-trail/api/v1.0/journalLog/trip/listForPage',
    method: 'POST',
    body: {
      'vin': car['vin'],
      'current': page,
      'pageSize': 20,
      'startTime': from?.millisecondsSinceEpoch ?? 0,
      'endTime': (until ?? DateTime.now()).millisecondsSinceEpoch,
    },
  );
  Future<dynamic> drivingTrack(Json car, Json trip) => feature(
    car,
    Uri(
      path: '/ms-vehicle-trail/api/v1.0/journalLog/trackpoint/list',
      queryParameters: {
        'vin': '${car['vin']}',
        'tripId': '${trip['id']}',
        'startTime': '${DateTime.parse(trip['start']).millisecondsSinceEpoch}',
        'endTime': '${DateTime.parse(trip['end']).millisecondsSinceEpoch}',
      },
    ).toString(),
  );
  Future<dynamic> recordingSwitch(Json car, bool on) => feature(
    car,
    '/ms-vehicle-trail/api/v1.1/journalLog/onOff',
    method: 'POST',
    body: commandBody('JOU', on ? 'start' : 'stop', {'jou': on ? '1' : '0'}),
  );
  Future<void> setDefault(Json car) async {
    await feature(
      car,
      '/ms-vehicle-core/api/v1.0/vehicle/set-default-vehicle',
      method: 'POST',
      body: {'vin': car['vin']},
    );
  }
}

Json commandBody(
  String service,
  String command,
  Map<String, dynamic> parameters,
) => {
  'serviceId': service,
  'command': command,
  'setting': {
    'serviceParameters': [
      for (final e in parameters.entries) {'key': e.key, 'value': e.value},
    ],
  },
};
List<Json> objectList(dynamic data) {
  if (data is List) {
    return data
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }
  if (data is Map) {
    for (final k in [
      'records',
      'list',
      'rows',
      'items',
      'content',
      'shareList',
      'messageList',
      'tripList',
      'trackpoints',
      'trackPoints',
      'data',
    ]) {
      if (data[k] is List || data[k] is Map) {
        return objectList(data[k]);
      }
    }
  }
  return [];
}
