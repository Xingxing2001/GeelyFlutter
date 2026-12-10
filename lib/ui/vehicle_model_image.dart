import 'package:material_ui/material_ui.dart';
import 'car_view.dart';

/// Exterior paint only: glass, lamps, cabin and mechanical parts stay original.
class VehicleModelImage extends StatelessWidget {
  final ImageProvider image;
  final Color? paint;
  final bool chassis;
  const VehicleModelImage({
    super.key,
    required this.image,
    this.paint,
    this.chassis = false,
  });
  @override
  Widget build(BuildContext context) {
    Widget layer() => Image(
      image: image,
      fit: BoxFit.fill,
      excludeFromSemantics: true,
      gaplessPlayback: true,
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        layer(),
        if (paint != null)
          ClipPath(
            clipper: _Exterior(chassis),
            child: ColorFiltered(
              colorFilter: paintFilter(paint!),
              child: layer(),
            ),
          ),
      ],
    );
  }
}

class _Exterior extends CustomClipper<Path> {
  final bool chassis;
  const _Exterior(this.chassis);
  @override
  Path getClip(Size size) {
    Path polygon(List<Offset> points) => Path()
      ..addPolygon(
        points
            .map((p) => Offset(p.dx * size.width, p.dy * size.height))
            .toList(),
        true,
      );
    var path = Path()..addRect(Offset.zero & size);
    void remove(List<Offset> points) {
      path = Path.combine(PathOperation.difference, path, polygon(points));
    }

    if (chassis) {
      // Remove engine, exhaust, suspension and the four wheels from the tint.
      remove(const [
        Offset(.20, .07),
        Offset(.80, .07),
        Offset(.82, .94),
        Offset(.18, .94),
      ]);
      for (final left in [true, false]) {
        for (final y in [.19, .69]) {
          final x = left ? .06 : .72;
          path = Path.combine(
            PathOperation.difference,
            path,
            Path()..addRect(
              Rect.fromLTWH(
                x * size.width,
                y * size.height,
                .22 * size.width,
                .22 * size.height,
              ),
            ),
          );
        }
      }
    } else {
      remove(const [
        Offset(.29, .194),
        Offset(.71, .194),
        Offset(.70, .609),
        Offset(.28, .609),
      ]);
      remove(const [
        Offset(.23, .676),
        Offset(.77, .676),
        Offset(.81, .765),
        Offset(.18, .765),
      ]);
      remove(const [
        Offset(.17, .22),
        Offset(.20, .23),
        Offset(.19, .59),
        Offset(.13, .69),
        Offset(.12, .66),
      ]);
      remove(const [
        Offset(.83, .22),
        Offset(.80, .23),
        Offset(.81, .59),
        Offset(.87, .69),
        Offset(.88, .66),
      ]);
      remove(const [
        Offset(.105, .744),
        Offset(.145, .792),
        Offset(.25, .811),
        Offset(.5, .819),
        Offset(.75, .811),
        Offset(.855, .792),
        Offset(.895, .744),
        Offset(.90, .775),
        Offset(.87, .805),
        Offset(.75, .825),
        Offset(.5, .835),
        Offset(.25, .825),
        Offset(.13, .805),
        Offset(.10, .775),
      ]);
    }
    return path;
  }

  @override
  bool shouldReclip(_Exterior old) => chassis != old.chassis;
}
