import '../api/geely_client.dart';

DateTime? fuelTime(dynamic value) {
  try {
    final n = int.tryParse('$value');
    if (n != null && n <= 0) return null;
    return n == null
        ? DateTime.tryParse('$value')
        : DateTime.fromMillisecondsSinceEpoch(n < 100000000000 ? n * 1000 : n);
  } catch (_) {
    return null;
  }
}

double? fuelNumber(dynamic value) {
  final n = double.tryParse('$value');
  return n != null && n.isFinite && n >= 0 ? n : null;
}

abstract final class FuelLedger {
  static void observe(Json data, String vin, Json report) {
    final level = fuelNumber(report['runningStatus']?['fuelLevelPct']);
    final time = fuelTime(report['updateTime']);
    if (vin.isEmpty || level == null || level > 100 || time == null) return;
    final epoch = time.millisecondsSinceEpoch;
    data['fuelBaselines'] ??= <String, dynamic>{};
    final previous = data['fuelBaselines'][vin];
    if (previous is Map && (previous['epoch'] as num? ?? 0) >= epoch) return;
    final odo = fuelNumber(report['additionalMaintenanceStatus']?['odometer']);
    if (previous is Map) {
      final before = fuelNumber(previous['percent']);
      if (before != null && level - before >= 5) {
        data['fuelEvents'] ??= <dynamic>[];
        final id = 'refuel-$vin-$epoch';
        if (!(data['fuelEvents'] as List).any((e) => e['id'] == id)) {
          (data['fuelEvents'] as List).insert(0, {
            'id': id,
            'vin': vin,
            'beforePercent': before,
            'afterPercent': level,
            'reportAt': time.toIso8601String(),
            'odometer': odo,
            'prompted': false,
          });
        }
      }
    }
    data['fuelBaselines'][vin] = {
      'percent': level,
      'epoch': epoch,
      'odometer': odo,
    };
  }

  static List<Json> intervals(List<Json> logs) {
    final rows = logs.where((r) => fuelTime(r['time']) != null).toList()
      ..sort((a, b) => fuelTime(a['time'])!.compareTo(fuelTime(b['time'])!));
    Json? anchor;
    double liters = 0, amount = 0;
    double? previousOdometer;
    final result = <Json>[];
    for (final row in rows) {
      final fill = fuelNumber(row['liters']),
          paid = fuelNumber(row['amount']),
          odo = fuelNumber(row['odometer']);
      if (fill == null || fill <= 0 || paid == null) {
        anchor = null;
        liters = 0;
        amount = 0;
        continue;
      }
      final full = row['fullTank'] == true && odo != null;
      if (odo != null && previousOdometer != null && odo < previousOdometer) {
        anchor = null;
        liters = 0;
        amount = 0;
      }
      if (odo != null) previousOdometer = odo;
      if (anchor != null) {
        liters += fill;
        amount += paid;
      }
      if (full) {
        if (anchor != null) {
          final km = odo - fuelNumber(anchor['odometer'])!;
          if (km > 0) {
            result.add({
              'start': anchor['time'],
              'end': row['time'],
              'distance': km,
              'liters': liters,
              'amount': amount,
              'lPer100': liters / km * 100,
              'costPer100': amount / km * 100,
            });
          }
        }
        anchor = row;
        liters = 0;
        amount = 0;
      }
    }
    return result;
  }

  static Json summary(List<Json> fuel, List<Json> expenses) {
    final intervalsList = intervals(fuel);
    double sum(List<Json> rows, String key) =>
        rows.fold(0.0, (v, r) => v + (fuelNumber(r[key]) ?? 0));
    final distance = sum(intervalsList, 'distance'),
        liters = sum(intervalsList, 'liters'),
        cost = sum(intervalsList, 'amount');
    return {
      'fuelAmount': sum(fuel, 'amount'),
      'expenseAmount': sum(expenses, 'amount'),
      'totalAmount': sum(fuel, 'amount') + sum(expenses, 'amount'),
      'distance': distance,
      'lPer100': distance > 0 ? liters / distance * 100 : null,
      'costPer100': distance > 0 ? cost / distance * 100 : null,
      'intervals': intervalsList,
    };
  }
}
