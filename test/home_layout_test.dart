import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingyue_app/main.dart';
import 'package:xingyue_app/api/geely_client.dart';
import 'package:xingyue_app/models/app_state.dart';
import 'package:xingyue_app/models/control_command.dart';
import 'package:xingyue_app/ui/home_page.dart';
import 'app_test.dart' show TestClient;

class HomeClient extends TestClient {
  @override
  Future<List<Json>> vehicles() async => [
    {
      'vin': 'TEST',
      'seriesName': '星越L·东方曜',
      'plateNo': '测试车辆',
      'ownerFlag': true,
      'tspHost': 'https://gric-hf-api.geely.com',
    },
  ];
}

void main() {
  for (final width in [360.0, 430.0]) {
    for (final scale in [1.0, 1.35]) {
      testWidgets(
        'compact home $width at text scale $scale has collapsible content and flat full-width navigation',
        (tester) async {
          tester.view.physicalSize = Size(width, 920);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final client = HomeClient()
            ..session = {'account': {}, 'phone': '13800000000'};
          final state = AppState(client)..starting = false;
          await state.reload();
          await tester.pumpWidget(XingyueApp(state: state));
          await tester.pumpAndSettle();
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await tester.pumpAndSettle();
          final homeContext = tester.element(find.byType(HomePage));
          expect(
            MediaQuery.textScalerOf(homeContext).scale(10),
            closeTo(10 * scale, .001),
          );
          expect(find.byType(HomePage), findsOneWidget);
          expect(find.text('剩余油量'), findsOneWidget);
          expect(find.bySemanticsLabel('续航 520 公里'), findsOneWidget);
          expect(find.bySemanticsLabel('近500公里油耗 — L/100km'), findsOneWidget);
          expect(find.bySemanticsLabel('总里程 12,680 km'), findsOneWidget);
          expect(find.textContaining('查看地图'), findsNothing);
          expect(find.textContaining('预约'), findsNothing);
          expect(find.bySemanticsLabel('一键强冷'), findsOneWidget);
          expect(find.bySemanticsLabel('一键强热'), findsNothing);
          expect(find.text('用车'), findsOneWidget);
          expect(find.bySemanticsLabel('查看车辆健康'), findsOneWidget);
          final nav = find
              .ancestor(of: find.text('爱车'), matching: find.byType(Material))
              .first;
          expect(tester.getSize(nav).width, width);
          expect(tester.widget<Material>(nav).borderRadius, isNull);
          await tester.drag(
            find.byType(CustomScrollView).first,
            const Offset(0, -600),
          );
          await tester.pumpAndSettle();
          expect(find.text('当地天气'), findsOneWidget);
          expect(
            find.bySemanticsLabel('续航 520 公里').hitTestable(),
            findsOneWidget,
          );
          expect(find.bySemanticsLabel('查看车辆健康').hitTestable(), findsNothing);
          final position = tester
              .state<ScrollableState>(
                find
                    .descendant(
                      of: find.byType(CustomScrollView).first,
                      matching: find.byType(Scrollable),
                    )
                    .first,
              )
              .position;
          expect(position.pixels, greaterThan(0));
          await tester.drag(
            find.byType(CustomScrollView).first,
            const Offset(0, 700),
          );
          await tester.pumpAndSettle();
          expect(find.bySemanticsLabel('查看车辆健康').hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }
  test('climate presets use existing air conditioning parameters only', () {
    for (final cool in [true, false]) {
      final command = ControlCommand.climatePreset(cool: cool);
      expect(command.body['serviceId'], 'ZAF');
      expect(command.body['setting']['serviceParameters'], [
        {'key': 'AC', 'value': true},
        {'key': 'AC.temp', 'value': cool ? '15.5' : '28.5'},
        {'key': 'AC.duration', 'value': 15},
      ]);
      expect(command.title, cool ? '一键强冷' : '一键强热');
      expect(command.body.containsKey('fakeStatus'), false);
    }
    final s = AppState(TestClient())
      ..status = {
        'runningStatus': {'aveFuelConsumption': '7.5'},
      };
    expect(s.value('runningStatus', 'aveFuelConsumption'), '7.5');
    s.status['runningStatus']['aveFuelConsumption'] = '65535';
    expect(s.value('runningStatus', 'aveFuelConsumption'), '—');
  });
}
