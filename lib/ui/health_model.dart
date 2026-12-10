import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../models/app_state.dart';
import 'cabin_assets.dart';
import 'design.dart';
import 'health_diagram.dart';

/// The shared car is turned 180 degrees. Driver side is on screen right.
class HealthModel extends StatelessWidget {
  final AppState state;
  const HealthModel({super.key, required this.state});
  @override
  Widget build(BuildContext c) => LayoutBuilder(
    builder: (c, box) {
      final width = math.min(box.maxWidth * .56, box.maxHeight * .6);
      final car = Rect.fromLTWH(
        (box.maxWidth - width) / 2,
        (box.maxHeight - width / .6) / 2,
        width,
        width / .6,
      );
      return Stack(
        children: [
          Positioned.fromRect(
            rect: car,
            child: RotatedBox(
              quarterTurns: 2,
              child: Image(
                image: windowsModel,
                fit: BoxFit.fill,
                excludeFromSemantics: true,
              ),
            ),
          ),
          for (final wheel in const [
            ('PassengerRear', true, .24),
            ('DriverRear', false, .24),
            ('Passenger', true, .77),
            ('Driver', false, .77),
          ])
            Positioned(
              left: wheel.$2 ? 0 : null,
              right: wheel.$2 ? null : 0,
              top: car.top + car.height * wheel.$3 - 28,
              child: Semantics(
                button: true,
                label:
                    '${tirePositions[wheel.$1]}胎压${tirePressure(state, wheel.$1)}bar，温度${tireTemperature(state, wheel.$1)}度',
                child: InkWell(
                  onTap: () => showTyreDetails(c, state, wheel.$1),
                  child: SizedBox(
                    width: 94,
                    child: Column(
                      crossAxisAlignment: wheel.$2
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.end,
                      children: [
                        Text(
                          tirePositions[wheel.$1]!,
                          style: type(12, color: mutedOf(c)),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          tirePressure(state, wheel.$1),
                          style: type(
                            18,
                            weight: FontWeight.w500,
                            color: tireWarning(state, wheel.$1)
                                ? Theme.of(c).colorScheme.error
                                : null,
                          ),
                        ),
                        Text(
                          'bar · ${tireTemperature(state, wheel.$1)} °C',
                          style: type(12, color: mutedOf(c)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}
