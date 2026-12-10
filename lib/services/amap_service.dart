import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../api/geely_client.dart';

class AmapService {
  Json config = {};
  final Map<String, String> _addresses = {};
  final http.Client transport;
  AmapService({http.Client? transport})
    : transport = transport ?? http.Client();
  Future<void> initialize() async {
    config = jsonDecode(await rootBundle.loadString('assets/maps/config.json'));
  }

  Future<Json> request(String path, Map<String, String> query) async {
    if (config.isEmpty) {
      await initialize();
    }
    final uri = Uri.https('restapi.amap.com', path, {
      'key': '${config['serviceKey']}',
      ...query,
    });
    try {
      final r = await transport.get(uri).timeout(const Duration(seconds: 15));
      final j = Map<String, dynamic>.from(jsonDecode(r.body));
      if (r.statusCode != 200 || j['status'] != '1') {
        throw GeelyException('高德服务暂不可用（${j['infocode'] ?? r.statusCode}）');
      }
      return j;
    } on GeelyException {
      rethrow;
    } catch (_) {
      throw const GeelyException('地图连接失败，请重试');
    }
  }

  final Map<String, ({DateTime at, Json data})> _weather = {};
  final Map<String, Uint8List> _previews = {};

  Future<Json> weatherAt(double lat, double lon, {bool refresh = false}) async {
    final cell = '${lat.toStringAsFixed(2)},${lon.toStringAsFixed(2)}';
    final cached = _weather[cell];
    if (!refresh &&
        cached != null &&
        DateTime.now().difference(cached.at) < const Duration(minutes: 10)) {
      return cached.data;
    }
    final geo = await request('/v3/geocode/regeo', {
      'location': '$lon,$lat',
      'extensions': 'base',
    });
    final code = geo['regeocode']?['addressComponent']?['adcode'];
    if (code is! String || !RegExp(r'^\d{6}$').hasMatch(code)) {
      throw const GeelyException('暂未获取到车辆所在城市');
    }
    final result = await request('/v3/weather/weatherInfo', {
      'city': code,
      'extensions': 'base',
    });
    final lives = result['lives'];
    if (lives is! List || lives.isEmpty || lives.first is! Map) {
      throw const GeelyException('暂无当地天气');
    }
    final data = Map<String, dynamic>.from(lives.first);
    if (_weather.length >= 20) _weather.remove(_weather.keys.first);
    _weather[cell] = (at: DateTime.now(), data: data);
    return data;
  }

  Future<Uint8List> mapPreview(double lat, double lon) async {
    final center = '${lon.toStringAsFixed(5)},${lat.toStringAsFixed(5)}';
    if (_previews.containsKey(center)) return _previews[center]!;
    if (config.isEmpty) await initialize();
    final uri = Uri.https('restapi.amap.com', '/v3/staticmap', {
      'key': '${config['serviceKey']}',
      'location': center,
      'zoom': '15',
      'size': '400*260',
      'scale': '2',
    });
    try {
      final response = await transport
          .get(uri)
          .timeout(const Duration(seconds: 15));
      final bytes = response.bodyBytes;
      final png =
          bytes.length > 8 &&
          bytes[0] == 137 &&
          bytes[1] == 80 &&
          bytes[2] == 78 &&
          bytes[3] == 71;
      final jpg = bytes.length > 3 && bytes[0] == 255 && bytes[1] == 216;
      if (response.statusCode != 200 || (!png && !jpg)) {
        throw const GeelyException('位置地图暂不可用');
      }
      if (_previews.length >= 8) _previews.remove(_previews.keys.first);
      _previews[center] = bytes;
      return bytes;
    } on GeelyException {
      rethrow;
    } catch (_) {
      throw const GeelyException('位置地图加载失败');
    }
  }

  Future<String> address(double lat, double lon) async {
    final cacheKey = "${lat.toStringAsFixed(5)},${lon.toStringAsFixed(5)}";
    if (_addresses.containsKey(cacheKey)) {
      return _addresses[cacheKey]!;
    }
    final j = await request('/v3/geocode/regeo', {
      'location': '$lon,$lat',
      'extensions': 'base',
      'radius': '1000',
    });
    final address = '${j['regeocode']?['formatted_address'] ?? '暂无地址信息'}';
    if (_addresses.length > 50) {
      _addresses.remove(_addresses.keys.first);
    }
    _addresses[cacheKey] = address;
    return address;
  }

  Future<List<Json>> search(String keyword, {double? lat, double? lon}) async {
    final j = await request('/v3/place/text', {
      'keywords': keyword,
      'offset': '12',
      'extensions': 'base',
    });
    return ((j['pois'] as List?) ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .where(
          (e) =>
              e['location'] is String &&
              (e['location'] as String).contains(','),
        )
        .toList();
  }

  Future<Json> route(
    double fromLat,
    double fromLon,
    double lat,
    double lon, {
    bool walking = false,
  }) async {
    final j = await request(
      walking ? '/v3/direction/walking' : '/v3/direction/driving',
      {
        'origin': '$fromLon,$fromLat',
        'destination': '$lon,$lat',
        'extensions': 'base',
      },
    );
    final paths = (j['route']?['paths'] as List?) ?? [];
    if (paths.isEmpty) {
      throw const GeelyException('没有找到可用路线');
    }
    return Map<String, dynamic>.from(paths.first);
  }

  Future<Position> phoneLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const GeelyException('请先打开手机定位服务');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw const GeelyException('定位权限已关闭，请在系统设置中开启');
    }
    if (permission == LocationPermission.denied) {
      throw const GeelyException('未获得定位权限');
    }
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
  }

  Future<void> navigate(
    double lat,
    double lon,
    String name, {
    String mode = 'amap',
  }) async {
    final label = Uri.encodeComponent(name);
    // Coordinates are GCJ-02, which all of these use inside mainland China.
    final app = Uri.parse(switch (mode) {
      'tencent' =>
        'qqmap://map/routeplan?type=drive&to=$label&tocoord=$lat,$lon&referer=xingyue',
      'baidu' =>
        'baidumap://map/direction?destination=latlng:$lat,$lon|name:$label&coord_type=gcj02&mode=driving',
      'google' => 'google.navigation:q=$lat,$lon&mode=d',
      _ => 'amapuri://route/plan/?dlat=$lat&dlon=$lon&dname=$label&dev=0&t=0',
    });
    try {
      if (await canLaunchUrl(app) &&
          await launchUrl(app, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {
      // Fall through to the web version.
    }
    final web = switch (mode) {
      'tencent' => Uri.https('apis.map.qq.com', '/uri/v1/routeplan', {
        'type': 'drive',
        'to': name,
        'tocoord': '$lat,$lon',
        'referer': 'xingyue',
      }),
      'baidu' => Uri.https('api.map.baidu.com', '/direction', {
        'destination': 'latlng:$lat,$lon|name:$name',
        'mode': 'driving',
        'coord_type': 'gcj02',
        'output': 'html',
        'src': 'webapp.xingyue.app',
      }),
      'google' => Uri.https('www.google.com', '/maps/dir/', {
        'api': '1',
        'destination': '$lat,$lon',
        'travelmode': 'driving',
      }),
      _ => Uri.https('uri.amap.com', '/navigation', {
        'to': '$lon,$lat,$name',
        'mode': 'car',
        'src': 'Geely Relay',
        'coordinate': 'gaode',
        'callnative': '1',
      }),
    };
    if (!await launchUrl(web, mode: LaunchMode.externalApplication)) {
      throw const GeelyException('未能打开导航，请安装地图应用后重试');
    }
  }
}
