import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:xingyue_app/api/geely_client.dart';
import 'package:xingyue_app/models/fuel_ledger.dart';
import 'package:xingyue_app/models/garage_store.dart';

Json sample(num percent, int epoch, {double odo = 1000}) => {
  'updateTime': epoch,
  'runningStatus': {'fuelLevelPct': percent},
  'additionalMaintenanceStatus': {'odometer': odo},
};
Json fill(
  int day,
  double odo,
  double liters,
  bool full, {
  double price = 200,
}) => {
  'id': '$day',
  'time': '2026-12-${day.toString().padLeft(2, '0')}T12:00:00',
  'odometer': odo,
  'liters': liters,
  'amount': price,
  'fullTank': full,
};

class FailingWriteStorage extends FlutterSecureStorage {
  bool fail = false;
  @override
  Future<void> write({
    required String key,
    required String? value,
    AndroidOptions? aOptions,
    AppleOptions? iOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (fail) throw StateError('storage failure');
    await super.write(key: key, value: value);
  }
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  test('detects >=5 percentage points once and isolates cars', () {
    final data = <String, dynamic>{};
    FuelLedger.observe(data, 'A', sample(50, 1796500000000));
    expect(data['fuelEvents'], null);
    FuelLedger.observe(data, 'A', sample(55, 1796500100000));
    expect((data['fuelEvents'] as List).length, 1);
    FuelLedger.observe(data, 'A', sample(90, 1796500100000));
    FuelLedger.observe(data, 'A', sample(90, 1796500000000));
    expect((data['fuelEvents'] as List).length, 1);
    FuelLedger.observe(data, 'B', sample(99, 1796500200000));
    expect((data['fuelEvents'] as List).length, 1);
  });
  test(
    'invalid sentinels and smaller increase never manufacture refuelling',
    () {
      final data = <String, dynamic>{};
      FuelLedger.observe(data, 'A', sample(20, 0));
      FuelLedger.observe(data, 'A', sample(50, 1796500000000));
      expect(data['fuelEvents'], null);
      FuelLedger.observe(data, 'A', sample(54.9, 1796500100000));
      FuelLedger.observe(data, 'A', sample(255, 1796500200000));
      FuelLedger.observe(data, 'A', sample(double.nan, 1796500300000));
      expect(data['fuelEvents'], null);
      expect(data['fuelBaselines']['A']['percent'], 54.9);
    },
  );
  test('full-to-full counts partial fills but excludes initial fill', () {
    final intervals = FuelLedger.intervals([
      fill(1, 1000, 50, true),
      fill(2, 1250, 20, false),
      fill(3, 1500, 25, true),
    ]);
    expect(intervals.single['distance'], 500);
    expect(intervals.single['liters'], 45);
    expect(intervals.single['lPer100'], 9);
    expect(intervals.single['costPer100'], 80);
    expect(
      FuelLedger.intervals([fill(1, 1000, 50, true), fill(2, 1250, 20, false)]),
      isEmpty,
    );
  });
  test('odometer rollback breaks interval even above its anchor', () {
    expect(
      FuelLedger.intervals([
        fill(1, 1000, 50, true),
        fill(2, 1500, 20, false),
        fill(3, 1400, 25, true),
      ]),
      isEmpty,
    );
  });
  test(
    'manual edit/delete recomputes statistics and fuel events link once',
    () async {
      final store = GarageStore(const FlutterSecureStorage());
      await store.open('test');
      FuelLedger.observe(store.data, 'A', sample(50, 1796500000000));
      FuelLedger.observe(store.data, 'A', sample(70, 1796500100000));
      final event = store.fuelEvents('A').single;
      await store.markFuelPrompted('A', event['id']);
      await store.saveFuel('A', fill(1, 1000, 50, true), eventId: event['id']);
      await store.saveFuel('A', fill(1, 1000, 50, true), eventId: event['id']);
      expect(store.records('fuelLogs', 'A').length, 1);
      expect(store.fuelEvents('A'), isEmpty);
      await store.saveFuel('A', fill(3, 1500, 45, true));
      expect(
        FuelLedger.summary(store.records('fuelLogs', 'A'), [])['lPer100'],
        9,
      );
      await store.remove('fuelLogs', '3');
      expect(
        FuelLedger.summary(store.records('fuelLogs', 'A'), [])['lPer100'],
        null,
      );
    },
  );
  test('storage failure restores only fuel edit and prompt marker', () async {
    final storage = FailingWriteStorage();
    final garage = GarageStore(storage);
    await garage.open('test');
    FuelLedger.observe(garage.data, 'A', sample(50, 1796500000000));
    FuelLedger.observe(garage.data, 'A', sample(60, 1796500100000));
    await garage.save();
    final event = garage.fuelEvents('A').single;
    storage.fail = true;
    await expectLater(
      garage.markFuelPrompted('A', event['id']),
      throwsStateError,
    );
    expect(garage.fuelEvents('A').single['prompted'], false);
    garage.data['unrelated'] = 'keep';
    await expectLater(
      garage.saveFuel('A', fill(1, 1000, 50, true), eventId: event['id']),
      throwsStateError,
    );
    expect(garage.records('fuelLogs', 'A'), isEmpty);
    expect(garage.data['unrelated'], 'keep');
    expect(garage.fuelEvents('A').length, 1);
    storage.fail = false;
    await garage.saveFuel('A', fill(1, 1000, 50, true), eventId: event['id']);
    expect(garage.records('fuelLogs', 'A').length, 1);
  });
}
