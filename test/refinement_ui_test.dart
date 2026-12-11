import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingyue_app/api/geely_client.dart';
import 'package:xingyue_app/models/app_state.dart';
import 'package:xingyue_app/ui/design.dart';
import 'package:xingyue_app/ui/vehicle_pages.dart';
import 'package:xingyue_app/ui/control_pages.dart';
import 'package:xingyue_app/ui/trip_pages.dart';
import 'package:xingyue_app/ui/climate_page.dart';
import 'package:xingyue_app/ui/seat_page.dart';
import 'package:xingyue_app/ui/settings_pages.dart';
import 'package:xingyue_app/ui/cabin_assets.dart';
import 'app_test.dart' show TestClient, review;

class RefineClient extends TestClient {
  @override
  Future<Json> vehicle(
    String method,
    String path, {
    Json? car,
    Json? payload,
    Map<String, String>? extraHeaders,
  }) async {
    if (path.contains('vehicle-detail')) {
      return {
        'code': 0,
        'data': {
          'brandName': '吉利',
          'modelName': '星越 L 东方曜',
          'colorName': '极光银',
        },
      };
    }
    if (path.contains('trip/listForPage')) {
      return {
        'code': 0,
        'data': {
          'list': [
            {
              'tripId': 'TEST',
              'startTime': '2026-12-06T19:36:00',
              'endTime': '2026-12-06T21:35:43',
              'startAddress': '松山湖智能厂区',
              'endAddress': '盛荟 MIX Mall',
              'distance': 64.0,
              'fuelConsumption': 7.5,
              'avgSpeed': 32.1,
            },
          ],
        },
      };
    }
    return {'code': 0, 'data': []};
  }
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  setUpAll(() async {
    if (!const bool.fromEnvironment('REVIEW_SHOTS')) return;
    final barlow = FontLoader('Barlow');
    for (final weight in [200, 300, 400, 500, 600]) {
      barlow.addFont(
        Future.value(
          ByteData.sublistView(
            await File('assets/fonts/Barlow-$weight.ttf').readAsBytes(),
          ),
        ),
      );
    }
    await barlow.load();
    for (final family in ['sans-serif', 'Roboto']) {
      await (FontLoader(family)..addFont(
            Future.value(
              ByteData.sublistView(
                await File(
                  '/System/Library/Fonts/Supplemental/Arial Unicode.ttf',
                ).readAsBytes(),
              ),
            ),
          ))
          .load();
    }
    await (FontLoader('MaterialIcons')..addFont(
          Future.value(
            ByteData.sublistView(
              await File(
                '/Users/kyran/Library/Developer/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
              ).readAsBytes(),
            ),
          ),
        ))
        .load();
  });
  for (final scenario in [(390.0, 1.0), (360.0, 1.35)]) {
    for (final brightness in Brightness.values) {
      testWidgets('refined pages fit and interact $brightness $scenario', (
        tester,
      ) async {
        tester.view.physicalSize = Size(scenario.$1, 844);
        tester.platformDispatcher.textScaleFactorTestValue = scenario.$2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final client = RefineClient()
          ..session = {'account': {}, 'phone': '13800000000'};
        final state = AppState(client)..starting = false;
        await state.reload();
        state.capability = {
          'C_RWS_1': 'Y',
          'C_RWS_2': 'Y',
          'C_RWS_3': 'Y',
          'C_RWS_4': 'Y',
        };
        state.selected!['ownerFlag'] = true;
        Future<void> show(Widget page, String name) async {
          await tester.pumpWidget(
            RepaintBoundary(
              key: const ValueKey('review'),
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: appTheme(brightness),
                home: Scaffold(body: page),
              ),
            ),
          );
          await tester.pumpAndSettle();
          if (const bool.fromEnvironment('REVIEW_SHOTS')) {
            await tester.runAsync(() async {
              final context = tester.element(
                find.byKey(const ValueKey('review')),
              );
              for (final image in [
                cockpitModel,
                seatModel,
                windowsModel,
                chassisModel,
              ]) {
                await precacheImage(image, context);
              }
            });
            await tester.pump();
          }
          if (scenario.$2 == 1) {
            await review(tester, '$name-${brightness.name}-0.7.1');
          }
          expect(tester.takeException(), null);
        }

        state.garage.data['carAppearance'] = {
          state.vin: {'paint': 0xff1f4b8f},
        };
        await show(ClimatePage(state: state), 'climate-1.1.18');
        await show(SeatPage(state: state), 'seat-1.1.18');
        await show(SoftwarePage(state: state), 'software-1.1.18');
        await show(ControlsPage(state: state), 'controls-1.1.26');
        await show(WindowsPage(state: state), 'windows-1.1.18');
        final tags = [
          for (final n in ['主驾', '副驾', '左后', '右后'])
            tester.getRect(
              find.byWidgetPredicate(
                (w) =>
                    w is Semantics &&
                    RegExp('^$n(未知|已)').hasMatch(w.properties.label ?? ''),
              ),
            ),
        ];
        for (var i = 0; i < tags.length; i++) {
          for (var j = i + 1; j < tags.length; j++) {
            expect(tags[i].overlaps(tags[j]), false, reason: '$i $j');
          }
        }
        await tester.ensureVisible(find.text('天窗'));
        await tester.tap(find.text('天窗'));
        await tester.pumpAndSettle();
        expect(find.text('天窗'), findsNWidgets(2));
        await tester.ensureVisible(find.text('打开'));
        await tester.tap(find.text('打开'));
        await tester.pumpAndSettle();
        expect(find.text('确认打开天窗？'), findsOneWidget);
        await tester.tap(find.text('取消'));
        await tester.pumpAndSettle();
        expect(find.text('解锁车门'), findsNothing);
        for (final entry in ['执行成功', '结果待确认', '执行失败'].indexed) {
          await state.garage.upsert('commands', state.vin, {
            'id': 'prototype-${entry.$1}',
            'title': ['关闭车窗', '开启空调', '闪灯寻车'][entry.$1],
            'stage': entry.$2,
            'time': DateTime.now()
                .subtract(Duration(minutes: entry.$1 * 30))
                .toIso8601String(),
          });
        }
        await show(CommandHistoryPage(state: state), 'commands-1.1.17');
        expect(find.byIcon(Icons.check_rounded), findsOneWidget);
        expect(find.byIcon(Icons.schedule_rounded), findsOneWidget);
        expect(find.byIcon(Icons.cancel_outlined), findsOneWidget);
        await tester.tap(find.text('成功'));
        await tester.pumpAndSettle();
        expect(find.text('关闭车窗'), findsOneWidget);
        expect(find.text('开启空调'), findsNothing);
        await tester.tap(find.text('未完成'));
        await tester.pumpAndSettle();
        expect(find.text('关闭车窗'), findsNothing);
        expect(find.text('开启空调'), findsOneWidget);
        await show(VehicleDetailsPage(state: state), 'vehicle-1.1.17');
        await tester.tap(find.text('状态'));
        await tester.pumpAndSettle();
        expect(find.text('总里程'), findsOneWidget);
        if (scenario.$2 == 1) {
          await review(tester, 'vehicle-status-${brightness.name}-0.7.1');
        }
        await show(TripsPage(state: state), 'driving-log');
        expect(find.text('松山湖智能厂区'), findsOneWidget);
        await tester.tap(find.text('松山湖智能厂区'));
        await tester.pumpAndSettle();
        expect(find.text('日志详情'), findsOneWidget);
        expect(find.text('7.5 L/100km'), findsOneWidget);
        if (scenario.$2 == 1) {
          await review(tester, 'driving-detail-${brightness.name}-0.7.1');
        }
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
