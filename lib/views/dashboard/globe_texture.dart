import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'globe_geometry.dart';

void paintGlobe(Canvas canvas, GlobeKey key) {
  final view = GlobeView(key.longitude, key.latitude);
  final paint = Paint();
  final ink = Color(key.ink);
  for (final dot in key.density.dots) {
    final p = view.project(dot);
    if (p.z <= 0) continue;
    paint.color = ink.withValues(
      alpha: (dot.land ? .88 : .24) * p.z.clamp(0.0, 1.0),
    );
    canvas.drawCircle(
      Offset(195 + 184 * p.x, 195 + 184 * p.y),
      dot.land ? .7 + 1.4 * p.z : .58,
      paint,
    );
  }
}

ui.Image _render(GlobeKey key, {required bool bloom}) {
  final pixels = bloom ? (key.pixels / 2).ceil() : key.pixels;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(pixels / 390);
  if (bloom) {
    canvas.saveLayer(
      const Rect.fromLTWH(0, 0, 390, 390),
      Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5),
    );
  }
  paintGlobe(canvas, key);
  if (bloom) canvas.restore();
  final picture = recorder.endRecording();
  try {
    return picture.toImageSync(pixels, pixels);
  } finally {
    picture.dispose();
  }
}

class GlobeTexture extends StatefulWidget {
  const GlobeTexture({
    super.key,
    required this.texture,
    required this.view,
    required this.breath,
    required this.drift,
  });
  final GlobeKey texture;
  final ValueNotifier<GlobeKey> view;
  final Animation<double> breath, drift;

  @override
  State<GlobeTexture> createState() => _GlobeTextureState();
}

class _GlobeTextureState extends State<GlobeTexture> {
  late ui.Image _sharp, _bloom;

  @override
  void initState() {
    super.initState();
    _create();
  }

  void _create() {
    _sharp = _render(widget.texture, bloom: false);
    _bloom = _render(widget.texture, bloom: true);
  }

  void _release() {
    _sharp.dispose();
    _bloom.dispose();
  }

  @override
  void didUpdateWidget(GlobeTexture oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.texture != widget.texture) {
      _release();
      _create();
    }
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      SlideTransition(
        position: Tween(
          begin: Offset.zero,
          end: const Offset(.018, -.012),
        ).animate(widget.drift),
        child: ScaleTransition(
          scale: Tween(begin: 1.0, end: 1.045).animate(widget.breath),
          child: RepaintBoundary(
            child: RawImage(image: _bloom, fit: BoxFit.fill),
          ),
        ),
      ),
      RepaintBoundary(
        child: CustomPaint(painter: _Dots(widget.texture, widget.view, _sharp)),
      ),
    ],
  );
}

class _Dots extends CustomPainter {
  _Dots(this.texture, this.view, this.image) : super(repaint: view);
  final GlobeKey texture;
  final ValueNotifier<GlobeKey> view;
  final ui.Image image;

  @override
  void paint(Canvas canvas, Size size) {
    if (view.value == texture) {
      canvas.drawImageRect(
        image,
        Offset.zero & Size.square(image.width.toDouble()),
        Offset.zero & size,
        Paint(),
      );
      return;
    }
    canvas.save();
    canvas.scale(size.width / 390);
    paintGlobe(canvas, view.value);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Dots oldDelegate) =>
      oldDelegate.image != image || oldDelegate.view != view;
}
