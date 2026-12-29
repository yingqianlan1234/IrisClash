part of 'globe_scene.dart';

class _OrbitGeometry {
  _OrbitGeometry(this.region, this.global)
    : route = globeRoute(region, global),
      signature = Orbit.forRegion(region);
  final String? region;
  final List<GlobeDot> route;
  final Orbit signature;
  static final _equator = [for (var i = 0; i <= 90; i++) globePoint(i * 4, 0)];
  final bool global;
  GlobeKey? _camera;
  Offset? _origin;
  List<Offset?> _points = const [];
  List<Offset?> _belt = const [];

  void _project(GlobeKey key) {
    if (key == _camera) return;
    _camera = key;
    final camera = GlobeView(key.longitude, key.latitude);
    Offset? point(GlobeDot dot) {
      final p = camera.visible(dot);
      return p == null ? null : Offset(184 * p.x, 184 * p.y);
    }

    _origin = point(localAnchor);
    _points = route.map(point).toList(growable: false);
    if (global) _belt = _equator.map(point).toList(growable: false);
  }

  int length(double progress) =>
      (44 * Curves.easeOut.transform(progress)).round();
}

class _OrbitTrack extends CustomPainter {
  _OrbitTrack(
    this.geometry,
    this.view,
    this.progress,
    this.active,
    this.retry,
    this.color,
  ) : super(repaint: Listenable.merge([view, progress]));
  final _OrbitGeometry geometry;
  final ValueNotifier<GlobeKey> view;
  final Animation<double> progress;
  final bool active, retry;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    geometry._project(view.value);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.width / 390);
    final pen = Paint()
      ..color = color
      ..strokeWidth = 1.35 * 390 / size.width;
    final origin = geometry._origin;
    final global = geometry.global;
    if (active && origin != null) {
      final dark = Color(view.value.ink).computeLuminance() > .5;
      canvas.drawCircle(
        origin,
        3 * 390 / size.width,
        Paint()..color = Color(dark ? 0xFFA8A8A8 : 0xFF525252),
      );
    }

    if (global && active) {
      Offset? prev;
      for (final p in geometry._belt) {
        if (p != null && prev != null) {
          canvas.drawLine(prev, p, pen..color = color.withValues(alpha: .2));
        }
        prev = p;
      }
      pen.color = color;
    }

    if (geometry.route.isNotEmpty && progress.value > 0) {
      final pts = geometry._points;
      final n = geometry.length(progress.value);
      final signature = geometry.signature;
      for (var i = 1; i <= n; i++) {
        final p = pts[i - 1], q = pts[i];
        if (p == null || q == null || retry && i % 4 < 2) continue;
        canvas.drawLine(p, q, pen);
        if (signature == Orbit.taipei) {
          canvas.drawLine(p.translate(3, 0), q.translate(3, 0), pen);
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OrbitTrack old) =>
      old.geometry != geometry ||
      old.view != view ||
      old.progress != progress ||
      old.active != active ||
      old.retry != retry ||
      old.color != color;
}

class _OrbitPainter extends CustomPainter {
  _OrbitPainter(
    this.frames,
    this.view,
    this.progress,
    this.lock,
    this.ripple,
    this.flow,
    this.geometry,
    this.slow,
    this.link,
    this.color,
    this.active,
  ) : super(repaint: Listenable.merge([view, frames]));
  final GlobeFrames frames;
  final ValueNotifier<GlobeKey> view;
  final Animation<double> progress, lock, ripple, flow;
  final _OrbitGeometry geometry;
  final bool slow, active;
  final GlobeLink link;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    geometry._project(view.value);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.width / 390);
    final pen = Paint()
      ..color = color
      ..strokeWidth = 1.35 * 390 / size.width;
    final origin = geometry._origin;
    if (ripple.value < 1) {
      final r = Curves.easeOut.transform(ripple.value);
      canvas.drawCircle(
        Offset.zero,
        24 + 158 * r,
        Paint()
          ..color = color.withValues(alpha: .28 * (1 - r))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }

    final phase = flow.value;
    final retry = active && link == GlobeLink.reconnecting;
    if (active && link == GlobeLink.probing) {
      canvas.drawArc(
        Rect.fromCircle(center: origin ?? Offset.zero, radius: 24),
        phase * 2 * math.pi,
        2.4,
        false,
        pen..style = PaintingStyle.stroke,
      );
    }
    if (retry) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: 189),
        phase * 2 * math.pi,
        4.6,
        false,
        pen..style = PaintingStyle.stroke,
      );
      if (geometry.route.isEmpty || progress.value == 0) {
        final start = origin ?? Offset.zero;
        for (var i = 0; i < 12; i += 2) {
          canvas.drawLine(
            Offset.lerp(start, const Offset(-90, -78), i / 12)!,
            Offset.lerp(start, const Offset(-90, -78), (i + 1) / 12)!,
            pen,
          );
        }
      }
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset.zero,
          width: 368 * (.1 + .9 * phase),
          height: 368,
        ),
        -1.5,
        2.8,
        false,
        pen..style = PaintingStyle.stroke,
      );
    }

    if (!retry && geometry.route.isNotEmpty && progress.value > 0) {
      _drawLights(canvas, pen, phase, 390 / size.width);
    }
    canvas.restore();
  }

  void _drawLights(Canvas canvas, Paint pen, double phase, double unit) {
    final pts = geometry._points;
    final n = geometry.length(progress.value);
    final signature = geometry.signature;
    final global = geometry.global;
    final count = global ? 2 : signature.lights;
    for (var i = 0; i < count; i++) {
      final t =
          ((slow ? phase + .024 * math.sin(phase * 12 * math.pi) : phase) +
              i / count) %
          1;
      final p = pts[(n * t).round()];
      if (p != null) {
        canvas.drawCircle(p, 2.5 * unit, pen..style = PaintingStyle.fill);
      }
    }
    final end = pts.last;
    if (end != null && n == 44) {
      canvas.drawCircle(end, 3, pen..style = PaintingStyle.fill);
      pen
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 * unit;
      if (lock.value < 1) {
        final t = Curves.easeOut.transform(lock.value);
        canvas.drawCircle(
          end,
          26 - 22 * t,
          pen..color = color.withValues(alpha: 1 - t),
        );
        pen.color = color;
      }
      if (signature == Orbit.tokyo) {
        canvas.drawLine(end.translate(-10, 0), end.translate(10, 0), pen);
        canvas.drawLine(end.translate(0, -10), end.translate(0, 10), pen);
      }
      for (
        var i = 0;
        i <
            (signature == Orbit.singapore || signature == Orbit.hongKong
                ? 2
                : 1);
        i++
      ) {
        final t = signature == Orbit.hongKong ? i * .5 : (phase + i * .5) % 1;
        pen.color = color.withValues(alpha: 1 - t);
        final rect = Rect.fromCircle(center: end, radius: (6 + 10 * t) * unit);
        if (slow) {
          for (var j = 0; j < 8; j++) {
            canvas.drawArc(rect, j * math.pi / 4, .48, false, pen);
          }
        } else {
          canvas.drawOval(rect, pen);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_OrbitPainter old) =>
      old.frames != frames ||
      old.view != view ||
      old.progress != progress ||
      old.lock != lock ||
      old.ripple != ripple ||
      old.flow != flow ||
      old.geometry != geometry ||
      old.slow != slow ||
      old.link != link ||
      old.color != color ||
      old.active != active;
}

class _Ticks extends CustomPainter {
  const _Ticks(this.ink);
  final Color ink;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final pen = Paint()..color = ink.withValues(alpha: .55);
    final radius = size.width * .49;
    for (var i = 0; i < 72; i++) {
      final unit = Offset.fromDirection(math.pi * i / 36);
      canvas.drawLine(
        center + unit * radius,
        center + unit * (radius - (i % 6 == 0 ? 10 : 4)),
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(_Ticks oldDelegate) => oldDelegate.ink != ink;
}

class HorizonGeometry {
  HorizonGeometry(this.size);
  final Size size;
  double get edge =>
      math.max(198.0, size.width * .48).clamp(0.0, size.width * .69);
  double get radius =>
      math.min(size.shortestSide * 1.49 * 184 / 390, (size.width - edge) * .85);
  double get shift => edge + radius - size.width / 2;
  double get scale => radius * 390 / (184 * size.shortestSide);
  double inset(double fraction) {
    final y = radius * fraction;
    return (radius - math.sqrt(radius * radius - y * y)).clamp(0.0, 30.0);
  }
}

Offset globeLabelOffset(GlobeView camera, List<GlobeDot> route, double size) =>
    _labelPlacement(camera, route, size, 28, null)?.$1 ?? Offset.zero;

(Offset, Offset?)? _labelPlacement(
  GlobeView camera,
  List<GlobeDot> route,
  double size,
  double width,
  Rect? hud,
) {
  if (route.length < 4 || size < width + 16 || size < 34) return null;
  final scale = size * 184 / 390;
  final points = [for (final dot in route) camera.project(dot)];
  Offset pixel(int i) => Offset(points[i].x, points[i].y) * scale;
  final end = pixel(points.length - 1);
  final tangent = (end - pixel(points.length - 4)).direction;
  final x = size / 2 - width / 2 - 8, y = size / 2 - 17;
  for (final radius in [22.0, 30.0]) {
    (Offset, Offset?)? best;
    var score = -double.infinity;
    for (var i = 0; i < 16; i++) {
      final angle = i * math.pi / 8;
      final target =
          end + Offset.fromDirection(angle, radius + math.max(width, 18) / 2);
      final center = Offset(target.dx.clamp(-x, x), target.dy.clamp(-y, y));
      final rect = Rect.fromCenter(center: center, width: width, height: 18);
      if (hud != null && rect.overlaps(hud.inflate(12))) continue;
      final nearest = Offset(
        end.dx.clamp(rect.left, rect.right),
        end.dy.clamp(rect.top, rect.bottom),
      );
      if ((nearest - end).distance < 22) continue;
      var gap = double.infinity;
      for (var j = 0; j < points.length; j++) {
        final delta = pixel(j) - center;
        final dx = math.max(0.0, delta.dx.abs() - width / 2),
            dy = math.max(0.0, delta.dy.abs() - 9);
        final distance = math.sqrt(dx * dx + dy * dy);
        if (distance < (j == 0 ? 14 : 10)) {
          gap = 0;
          break;
        }
        gap = math.min(gap, distance);
      }
      if (gap == 0) continue;
      final dot = math.cos((center - end).direction - tangent);
      final rank = gap + (dot >= 0 ? 6 : 0) - (dot < -.20 ? 24 : 0);
      if (rank > score) {
        score = rank;
        best = (center, radius == 30 ? nearest : null);
      }
    }
    if (best != null) return best;
  }
  return null;
}

class _Leader extends CustomPainter {
  const _Leader(this.end, this.edge, this.ink);
  final Offset end, edge;
  final Color ink;
  @override
  void paint(Canvas canvas, Size size) {
    final origin = size.center(Offset.zero);
    canvas.drawLine(
      origin + end + Offset.fromDirection((edge - end).direction, 5),
      origin + edge,
      Paint()
        ..color = ink
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_Leader old) =>
      old.end != end || old.edge != edge || old.ink != ink;
}

class HorizonBuoys extends StatelessWidget {
  const HorizonBuoys({
    super.key,
    required this.heading,
    required this.modes,
    required this.destination,
    required this.power,
  });
  final Widget heading, modes, destination, power;
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, box) {
        final horizon = HorizonGeometry(
          Size(box.maxWidth + 24, box.maxHeight - 44),
        );
        final width = (horizon.edge - 26).clamp(0.0, 390.0);
        Widget buoy(String name, double fraction, Widget child) {
          final x = horizon.inset(fraction);
          return Padding(
            padding: EdgeInsets.only(left: x),
            child: ConstrainedBox(
              key: ValueKey('horizon-$name'),
              constraints: BoxConstraints(
                maxWidth: (width - x).clamp(0.0, 390.0),
              ),
              child: child,
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            buoy('status', .62, heading),
            buoy('mode', .36, modes),
            buoy('exit', 0, destination),
            buoy('power', .54, power),
          ],
        );
      },
    );
  }
}
