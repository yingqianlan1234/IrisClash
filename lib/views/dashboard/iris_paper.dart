import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

class IrisPaper extends CustomPainter {
  const IrisPaper();

  static final _grain = _tile();

  static Paint _tile() {
    const side = 128;
    final random = math.Random(1);
    final shades = List.generate(5, (_) => <Offset>[]);
    for (var y = 0; y < side; y++) {
      for (var x = 0; x < side; x++) {
        shades[random.nextInt(shades.length)].add(Offset(x + .5, y + .5));
      }
    }
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint()..strokeWidth = 1;
    for (final (alpha, points) in shades.indexed) {
      canvas.drawPoints(
        ui.PointMode.points,
        points,
        paint..color = Color.fromARGB(alpha, 0, 0, 0),
      );
    }
    final picture = recorder.endRecording();
    final tile = picture.toImageSync(side, side);
    picture.dispose();
    final shader = ui.ImageShader(
      tile,
      TileMode.repeated,
      TileMode.repeated,
      Matrix4.identity().storage,
    );
    tile.dispose();
    return Paint()..shader = shader;
  }

  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawRect(Offset.zero & size, _grain);

  @override
  bool shouldRepaint(IrisPaper oldDelegate) => false;
}
