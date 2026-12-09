import 'package:flutter_test/flutter_test.dart';
import 'package:xingyue_app/models/app_state.dart';
import 'package:xingyue_app/models/real_fuel.dart';
import 'package:xingyue_app/ui/car_view.dart';
import 'package:xingyue_app/ui/settings_pages.dart';
import 'package:xingyue_app/ui/vehicle_status.dart';
import 'app_test.dart' show TestClient;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Map<String, dynamic> fill(num odo, num l, String t) => {
    'odometer': odo,
    'liters': l,
    'amount': l * 8,
    'fullTank': true,
    'time': t,
  };

  test('pumped litres use only the latest intervals', () {
    final logs = [
      fill(1000, 40, '2026-10-01'),
      fill(2000, 150, '2026-10-20'), // an old, thirsty stretch
      fill(2520, 46.8, '2026-11-20'), // 520 km at 9.0
    ];
    final f = RealFuel.pumped(logs, 2600)!;
    expect(f.lPer100, closeTo(9, .001));
    expect(f.km, 520);
    // Too long ago to describe the last 500 km.
    expect(RealFuel.pumped(logs, 3200), isNull);
    expect(RealFuel.pumped(logs, null), isNull);
  });

  test('a fill that was never logged cannot flatter the figure', () {
    final logs = [
      fill(1000, 40, '2026-10-01'),
      fill(3000, 45, '2026-11-20'), // 2000 km on 45 L: others went unlogged
    ];
    expect(RealFuel.pumped(logs, 3050), isNull);
    final two = [fill(1000, 40, '2026-11-01'), fill(1800, 40, '2026-12-01')];
    expect(RealFuel.pumped(two, 1850)!.lPer100, 5);
    expect(RealFuel.pumped(two, 1850, [1400]), isNull);
    expect(RealFuel.pumped(two, 1900, [1880])!.lPer100, 5);
  });

  test('trips are weighted by distance and cut at 500 km', () {
    final f = RealFuel.driven([
      {'distance': 300, 'fuelConsumption': 8},
      {'distance': 0, 'fuelConsumption': 99},
      {'distance': 10, 'fuelConsumption': null},
      {'distance': 400, 'fuelConsumption': 10},
      {'distance': 400, 'fuelConsumption': 30},
    ])!;
    expect(f.km, 500);
    expect(f.lPer100, closeTo((300 * 8 + 200 * 10) / 500, .001));
    expect(RealFuel.driven([]), isNull);
  });

  test('best source wins', () {
    final trips = [
      {'distance': 500, 'fuelConsumption': 6},
    ];
    RealFuel? of(List<Map<String, dynamic>> logs) =>
        RealFuel.of(fuelLogs: logs, trips: trips, odometer: 1600);
    expect(of([])!.source, '行程统计');
    expect(
      of([fill(1000, 40, '2026-11-01'), fill(1520, 50, '2026-12-01')])!.source,
      '加油实测',
    );
  });

  test('status list warns on any report and stays unknown without all', () {
    final s = AppState(TestClient());
    String value(String l) =>
        vehicleStatus(s).firstWhere((i) => i.label == l).value;
    expect(vehicleStatus(s).every((i) => i.tone == StatusTone.unknown), true);
    s.status = {
      'basic': {'speed': '0'},
      'drivingSafetyStatus': {
        'doorOpenStatusDriver': '1',
        'doorOpenStatusPassenger': '0',
        'trunkOpenStatus': '0',
      },
      'climateStatus': {'winPosDriver': '0'},
    };
    expect(value('车门'), '主驾未关');
    expect(value('车窗'), '暂无数据');
    expect(value('后备厢'), '已关闭');
    expect(value('行驶状态'), '已停车');
    expect(CarLook.of(s).frontDoor, true);
    expect(CarLook.of(s).rearDoor, false);
  });

  test('diagnostics never include identity or place', () {
    final s = AppState(TestClient())
      ..selected = {'vin': 'SECRETVIN'}
      ..status = {
        'basic': {
          'speed': '0',
          'position': {'latitude': '22.5', 'longitude': '114.1'},
        },
        'drivingSafetyStatus': {'trunkOpenStatus': '1', 'vin': 'L' * 17},
      };
    final text = statusDiagnostics(s);
    expect(text, contains('trunkOpenStatus'));
    for (final secret in ['SECRETVIN', '22.5', '114.1', 'L' * 17]) {
      expect(text, isNot(contains(secret)));
    }
  });
}
