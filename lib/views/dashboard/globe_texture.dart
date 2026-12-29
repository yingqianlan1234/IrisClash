import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'globe_geometry.dart';

class _DotBuffer {
  _DotBuffer(this.calibrating);
  final bool calibrating;
  static const _land = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.centerRight,
    colors: [Color(0xff525252), Color(0xff262626), Color(0xff111111)],
  );
  static const _sea = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.centerRight,
    colors: [Color(0xffBDBDBD), Color(0xff9E9E9E), Color(0xff858585)],
  );
  static const _bounds = Rect.fromLTWH(11, 11, 368, 368);
  static final _landInk = _land.createShader(_bounds);
  static final _seaInk = _sea.createShader(_bounds);
  static final _darkLand = const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.centerRight,
    colors: [Color(0xffE5E5E5), Color(0xffA3A3A3), Color(0xff737373)],
  ).createShader(_bounds);
  static final _darkSea = const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.centerRight,
    colors: [Color(0xff666666), Color(0xff4A4A4A), Color(0xff333333)],
  ).createShader(_bounds);
  static const steps = 16;
  final buckets = List.generate(steps * 2, (_) => Float32List(128));
  final lengths = Uint32List(steps * 2);

  void draw(Canvas canvas, GlobeKey key, double opacity) {
    lengths.fillRange(0, lengths.length, 0);
    final view = GlobeView(key.longitude, key.latitude);
    final ink = Color(key.ink);
    final paint = Paint()..strokeCap = StrokeCap.round;
    for (final dot in key.density.dots) {
      final p = view.visible(dot);
      if (p == null) continue;
      final i = (p.z * (steps - 1)).round() + (dot.land ? steps : 0);
      final index = lengths[i];
      var points = buckets[i];
      if (index == points.length) {
        points = buckets[i] = Float32List(index * 2)..setAll(0, points);
      }
      points[index] = 195 + 184 * p.x;
      points[index + 1] = 195 + 184 * p.y;
      lengths[i] = index + 2;
    }
    final dark = calibrating && ink.computeLuminance() > .5;
    final densityScale = calibrating
        ? math.pow(5400 / key.density.count, .26).toDouble()
        : 1.0;
    for (var i = 0; i < buckets.length; i++) {
      if (lengths[i] == 0) continue;
      final z = (i % steps) / (steps - 1);
      final solid = i >= steps;
      if (calibrating) {
        paint
          ..shader = dark
              ? (solid ? _darkLand : _darkSea)
              : (solid ? _landInk : _seaInk)
          ..color = ink.withValues(alpha: opacity)
          ..strokeWidth = (solid ? 3.2 : 1.64) * (.48 + .52 * z) * densityScale;
      } else {
        paint
          ..color = ink.withValues(alpha: (solid ? .88 : .24) * z * opacity)
          ..strokeWidth = solid ? 1.4 + 2.8 * z : 1.16;
      }
      canvas.drawRawPoints(
        ui.PointMode.points,
        Float32List.sublistView(buckets[i], 0, lengths[i]),
        paint,
      );
    }
  }

  Future<ui.Image> render(GlobeKey key, {ui.Image? source}) async {
    final pixels = key.pixels.clamp(
      1,
      source == null ? GlobeTexture.maxPixels : 192,
    );
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(pixels / 390);
    if (source == null) {
      draw(canvas, key, 1);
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

    final picture = recorder.endRecording();
    try {
      return await picture.toImage(pixels, pixels);
    } finally {
      picture.dispose();
    }
  }
}

class GlobeTexture extends StatefulWidget {
  const GlobeTexture({
    super.key,
    required this.texture,
    required this.view,
    this.opacity = 1,
    this.calibrating = false,
  });
  final bool calibrating;
  static const maxPixels = 4096;
  final GlobeKey texture;
  final ValueNotifier<GlobeKey> view;
  final double opacity;
  @override
  State<GlobeTexture> createState() => _GlobeTextureState();
}

class _Bake {
  const _Bake(this.key, this.sharp, this.bloom);
  final GlobeKey key;
  final ui.Image sharp, bloom;
  void dispose() {
    sharp.dispose();
    bloom.dispose();
  }
}

class _GlobeTextureState extends State<GlobeTexture>
    with SingleTickerProviderStateMixin {
  late final _dots = _DotBuffer(widget.calibrating);
  late final _halo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 150),
  );
  _Bake? _ready;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    widget.view.addListener(_syncHalo);
    unawaited(_refresh());
  }

  void _syncHalo() {
    if (_ready?.key == widget.view.value) {
      if (_halo.isDismissed) _halo.forward();
    } else if (!_halo.isDismissed) {
      _halo.reset();
    }
  }

  Future<void> _refresh() async {
    if (_busy) return;
    _busy = true;
    try {
      while (mounted && _ready?.key != widget.texture) {
        final key = widget.texture;
        final sharp = await _dots.render(key);
        ui.Image? bloom;
        try {
          if (!mounted || key != widget.texture) continue;
          bloom = await _dots.render(key, source: sharp);
        } finally {
          if (bloom == null) sharp.dispose();
        }
        final next = _Bake(key, sharp, bloom);
        if (!mounted || key != widget.texture) {
          next.dispose();
          continue;
        }
        _ready?.dispose();
        setState(() => _ready = next);
        _syncHalo();
      }
    } finally {
      _busy = false;
    }
  }

  @override
  void didUpdateWidget(GlobeTexture oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.view != widget.view) {
      oldWidget.view.removeListener(_syncHalo);
      widget.view.addListener(_syncHalo);
      _syncHalo();
    }
    if (oldWidget.texture != widget.texture) unawaited(_refresh());
  }

  @override
  void dispose() {
    widget.view.removeListener(_syncHalo);
    _halo.dispose();
    _ready?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _Dots(
      widget.texture,
      widget.view,
      widget.opacity,
      _ready,
      _dots,
      _halo,
    ),
  );
}

class _Dots extends CustomPainter {
  _Dots(this.texture, this.view, this.opacity, this.ready, this.dots, this.halo)
    : super(repaint: Listenable.merge([view, halo]));
  final GlobeKey texture;
  final ValueNotifier<GlobeKey> view;
  final double opacity;
  final _Bake? ready;
  final _DotBuffer dots;
  final Animation<double> halo;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = ready;
    final camera = view.value;
    if (frame != null && frame.key == camera) {
      final paint = Paint()..filterQuality = FilterQuality.low;
      void layer(ui.Image image, double alpha) {
        canvas.drawImageRect(
          image,
          Offset.zero & Size.square(image.width.toDouble()),
          Offset.zero & size,
          paint..color = const Color(0xffffffff).withValues(alpha: alpha),
        );
      }

      layer(frame.bloom, opacity * halo.value);
      layer(frame.sharp, opacity);
      return;
    }
    final key = dots.calibrating && camera.density != texture.density
        ? (
            longitude: camera.longitude,
            latitude: camera.latitude,
            density: texture.density,
            pixels: camera.pixels,
            ink: camera.ink,
          )
        : camera;
    canvas.save();
    canvas.scale(size.width / 390);
    dots.draw(canvas, key, opacity);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Dots oldDelegate) =>
      oldDelegate.ready != ready ||
      oldDelegate.view != view ||
      oldDelegate.texture != texture ||
      oldDelegate.halo != halo ||
      oldDelegate.opacity != opacity;
}

class GlobeFog extends StatelessWidget {
  const GlobeFog({
    super.key,
    required this.surface,
    required this.limb,
    this.intensity,
  });
  final double? intensity;
  final Color surface;
  final bool limb;
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(painter: _Fog(surface, limb, intensity)),
    ),
  );
}

class _Fog extends CustomPainter {
  const _Fog(this.surface, this.limb, this.intensity);
  final double? intensity;
  final Color surface;
  final bool limb;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final c = surface;
    final clear = c.withValues(alpha: 0);
    if (intensity case final fog?) {
      final start = .87 - .38 * fog;
      final end = .965 - .07 * fog;
      final fade = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: [
          0,
          .24,
          for (var i = 0; i <= 16; i++) start + (end - start) * i / 16,
        ],
        colors: [
          c,
          clear,
          for (var i = 0; i <= 16; i++) c.withValues(alpha: smoothFog(i / 16)),
        ],
      );
      final mist = LinearGradient(
        stops: [0, .15 * fog, 1 - .15 * fog, 1],
        colors: [c, clear, clear, c],
      );
      for (final gradient in [fade, mist]) {
        canvas.drawRect(rect, Paint()..shader = gradient.createShader(rect));
      }
      return;
    }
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
  }

  static double smoothFog(double t) => t * t * (3 - 2 * t);

  @override
  bool shouldRepaint(_Fog oldDelegate) =>
      oldDelegate.intensity != intensity ||
      oldDelegate.surface != surface ||
      oldDelegate.limb != limb;
}
