import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:xingyue_app/main.dart';
import 'package:xingyue_app/models/app_state.dart';
import 'package:xingyue_app/services/amap_service.dart';
import 'package:xingyue_app/ui/home_context_cards.dart';
import 'package:xingyue_app/ui/home_tiles.dart';
import 'app_test.dart' show TestClient, review;

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  setUpAll(() async {
    if (!const bool.fromEnvironment('REVIEW_SHOTS')) return;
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
    final font = FontLoader('Barlow');
    for (final weight in [200, 300, 400, 500, 600]) {
      font.addFont(
        Future.value(
          ByteData.sublistView(
            await File('assets/fonts/Barlow-$weight.ttf').readAsBytes(),
          ),
        ),
      );
    }
    await font.load();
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
  for (final dark in [false, true]) {
    for (final scale in [1.0, 1.35]) {
      testWidgets(
        'folded home has current-position and weather cards dark=$dark scale=$scale',
        (tester) async {
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final service = AmapService(
            transport: MockClient((r) async {
              final data = r.url.path.contains('regeo')
                  ? {
                      'status': '1',
                      'regeocode': {
                        'addressComponent': {'adcode': '110101'},
                      },
                    }
                  : {
                      'status': '1',
                      'lives': [
                        {
                          'city': '东城区',
                          'temperature': '23',
                          'weather': '晴',
                          'winddirection': '东',
                          'windpower': '≤3',
                          'humidity': '56',
                          'reporttime': '2026-12-10 23:00:00',
                        },
                      ],
                    };
              return http.Response(
                jsonEncode(data),
                200,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            }),
          )..config = {'serviceKey': 'test'};
          final state = AppState(
            TestClient()..session = {'account': {}, 'phone': '13800000000'},
            amap: service,
          )..starting = false;
          await state.reload();
          state.status['basic'] = <String, dynamic>{...state.status['basic']};
          state.status['basic']['position'] = {
            'latitude': 39.908,
            'longitude': 116.397,
            'marsCoordinates': true,
          };
          state.address = '北京市东城区 · 长安街';
          await state.appearance.setMode(
            dark ? ThemeMode.dark : ThemeMode.light,
          );
          await tester.pumpWidget(
            RepaintBoundary(
              key: const ValueKey('review'),
              child: XingyueApp(state: state),
            ),
          );
          await tester.pumpAndSettle();
          if (scale == 1) await review(tester, 'home-expanded-1.1.29-$dark');
          final scroll = tester
              .state<ScrollableState>(
                find
                    .descendant(
                      of: find.byType(CustomScrollView).first,
                      matching: find.byType(Scrollable),
                    )
                    .first,
              )
              .position;
          for (final offset in [150.0, 300.0, 450.0, 600.0]) {
            scroll.jumpTo(offset.clamp(0, scroll.maxScrollExtent));
            await tester.pumpAndSettle();
            if (find.text('车辆管理').evaluate().isNotEmpty) {
              final controls = find.ancestor(
                of: find.text('空调'),
                matching: find.byType(HomeTiles),
              );
              expect(
                tester.getRect(controls).bottom,
                lessThanOrEqualTo(tester.getRect(find.text('车辆管理')).top),
                reason:
                    'controls must scroll ahead of vehicle management at offset $offset',
              );
            }
            if (scale == 1) {
              await review(
                tester,
                'home-scroll-1.1.29-$dark-${offset.toInt()}',
              );
            }
          }
          await tester.drag(
            find.byType(CustomScrollView).first,
            const Offset(0, -650),
          );
          await tester.pumpAndSettle();
          await tester.runAsync(() async {
            await Future<void>.delayed(const Duration(milliseconds: 100));
          });
          await tester.pumpAndSettle();
          expect(find.byType(HomeContextCards), findsOneWidget);
          expect(
            find.bySemanticsLabel('空调，车内 26°').hitTestable(),
            findsNothing,
          );
          expect(find.text('东城区'), findsOneWidget);
          expect(find.text('23°'), findsOneWidget);
          expect(
            find.bySemanticsLabel('续航 520 公里').hitTestable(),
            findsOneWidget,
          );
          expect(find.bySemanticsLabel('查看车辆健康').hitTestable(), findsNothing);
          if (scale == 1) await review(tester, 'home-folded-1.1.29-$dark');
          expect(tester.takeException(), null);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }
}
