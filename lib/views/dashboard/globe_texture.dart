import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'globe_geometry.dart';
import 'globe_frames.dart';

void paintGlobe(Canvas canvas, GlobeKey key) {
  final view = GlobeView(key.longitude, key.latitude);
  final ink = Color(key.ink);
  final paint = Paint()..strokeCap = StrokeCap.round;
  const steps = 16;
  final buckets = List.generate(steps * 2, (_) => <Offset>[]);
  for (final dot in key.density.dots) {
    final p = view.visible(dot);
    if (p == null) continue;
    final i = (p.z * (steps - 1)).round() + (dot.land ? steps : 0);
    buckets[i].add(Offset(195 + 184 * p.x, 195 + 184 * p.y));
  }
  for (var i = 0; i < buckets.length; i++) {
    if (buckets[i].isEmpty) continue;
    final z = (i % steps) / (steps - 1);
    paint
      ..color = ink.withValues(alpha: (i >= steps ? .88 : .24) * z)
      ..strokeWidth = i >= steps ? 1.4 + 2.8 * z : 1.16;
    canvas.drawPoints(ui.PointMode.points, buckets[i], paint);
  }
}

ui.Image _render(GlobeKey key, {ui.Image? source}) {
  final pixels = source == null ? key.pixels : key.pixels.clamp(1, 192);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(pixels / 390);
  if (source == null) {
    paintGlobe(canvas, key);
  } else {
    canvas.drawImageRect(
      source,
      Offset.zero & Size.square(source.width.toDouble()),
      const Rect.fromLTWH(0, 0, 390, 390),
      Paint()
        ..filterQuality = FilterQuality.medium
        ..imageFilter = ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5),
    );
  }
  return _finish(recorder, pixels);
}

ui.Image _finish(ui.PictureRecorder recorder, int pixels) {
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
  late GlobeFrames _frames;

  @override
  void initState() {
    super.initState();
    _frames = GlobeFrames([widget.drift, widget.breath]);
    _create();
  }

  void _create() {
    _sharp = _render(widget.texture);
    _bloom = _render(widget.texture, source: _sharp);
  }

  void _release() {
    _sharp.dispose();
    _bloom.dispose();
  }

  @override
  void didUpdateWidget(GlobeTexture oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.drift != widget.drift || oldWidget.breath != widget.breath) {
      _frames.dispose();
      _frames = GlobeFrames([widget.drift, widget.breath]);
    }
    if (oldWidget.texture != widget.texture) {
      _release();
      _create();
    }
  }

  @override
  void dispose() {
    _frames.dispose();
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      RepaintBoundary(
        child: CustomPaint(
          painter: _Bloom(_frames, _bloom, widget.breath, widget.drift),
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

class _Bloom extends CustomPainter {
  _Bloom(GlobeFrames frames, this.image, this.breath, this.drift)
    : super(repaint: frames);
  final ui.Image image;
  final Animation<double> breath, drift;
  @override
  void paint(Canvas canvas, Size size) {
    final scale = 1 + .045 * breath.value;
    final center =
        size.center(Offset.zero) +
        Offset(.018, -.012) * (size.width * drift.value);
    canvas.drawImageRect(
      image,
      Offset.zero & Size.square(image.width.toDouble()),
      Rect.fromCenter(
        center: center,
        width: size.width * scale,
        height: size.height * scale,
      ),
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  @override
  bool shouldRepaint(_Bloom old) =>
      old.image != image || old.breath != breath || old.drift != drift;
}

class GlobeFog extends StatefulWidget {
  const GlobeFog({super.key, required this.surface, required this.limb});
  final Color surface;
  final bool limb;
  @override
  State<GlobeFog> createState() => _FogState();
}

class _FogState extends State<GlobeFog> {
  late ui.Image _image = _bake();
  ui.Image _bake() {
    const pixels = 128;
    const rect = Rect.fromLTWH(0, 0, 128, 128);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final c = widget.surface;
    final clear = c.withValues(alpha: 0);
    final limb = widget.limb;
    for (final gradient in [
      LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [c, clear, clear, c],
        stops: const [0, .17, .78, 1],
      ),
      RadialGradient(
        center: limb ? Alignment.centerLeft : const Alignment(0, -.24),
        radius: limb ? .85 : .42,
        colors: [limb ? c : c.withValues(alpha: .78), clear],
      ),
    ]) {
      canvas.drawRect(rect, Paint()..shader = gradient.createShader(rect));
    }
    return _finish(recorder, pixels);
  }

  @override
  void didUpdateWidget(GlobeFog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.surface != widget.surface || oldWidget.limb != widget.limb) {
      _image.dispose();
      _image = _bake();
    }
  }

  @override
  void dispose() {
    _image.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: RawImage(
        image: _image,
        fit: BoxFit.fill,
        filterQuality: FilterQuality.low,
      ),
    ),
  );
}
