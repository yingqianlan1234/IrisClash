import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'package:fl_clash/enum/enum.dart';
import 'globe_geometry.dart';
import 'globe_calibration.dart';
import 'package:fl_clash/models/config.dart';
import 'globe_texture.dart';

abstract final class GlobeMotion {
  static const grow = Duration(milliseconds: 520);
  static const retreat = Duration(milliseconds: 420);
  static const coast = Duration(milliseconds: 850);
  static const resume = Duration(milliseconds: 2400);
  static const settle = Duration(milliseconds: 380);
  static const expand = Duration(milliseconds: 440);
  static const threshold = .08;
  static const slowDelay = 300;
}

class GlobeScene extends StatefulWidget {
  const GlobeScene({
    super.key,
    required this.active,
    required this.mode,
    required this.region,
    required this.delay,
    required this.ink,
    this.connecting = false,
    this.hudText,
    this.surface,
  });
  final bool active, connecting;
  final Mode mode;
  final String? region;
  final int? delay;
  final String? hudText;
  final Color? surface;
  final Color ink;
  @override
  State<GlobeScene> createState() => _SceneState();
}

class _SceneState extends State<GlobeScene> with TickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(hours: 1),
  )..addListener(_tick);
  late final _flow = AnimationController(vsync: this);
  late final _progress = AnimationController(
    vsync: this,
    duration: GlobeMotion.grow,
    reverseDuration: GlobeMotion.retreat,
  );
  late final _breath = AnimationController(vsync: this);
  late final _coast = AnimationController(
    vsync: this,
    duration: GlobeMotion.coast,
  );
  final _watch = Stopwatch()..start();
  bool _light = false;
  bool _still = true, _drag = false;
  double _lon = 108, _lat = 16, _velocity = 0, _start = 0, _from = 0;
  int _last = 0, _resume = 0;
  ValueNotifier<GlobeKey>? _view;
  late GlobeKey _texture;
  IrisGlobeLayout? _layout;
  ValueChanged<IrisGlobeLayout>? _change;
  bool _refresh = true;
  String? _region;
  bool get _direct => widget.mode == Mode.direct;
  bool get _global => widget.mode == Mode.global;
  bool get _slow => !_direct && (widget.delay ?? 0) >= GlobeMotion.slowDelay;
  bool get _seeking => widget.active && !_direct && widget.connecting;
  bool get _moving => widget.active && !_still && !_light;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = GlobeScope.of(context);
    _light = scope?.light ?? false;
    final next = scope?.layout ?? const IrisGlobeLayout();
    if (_layout?.centerLon != next.centerLon ||
        _layout?.centerLat != next.centerLat ||
        (_change == null) != (scope?.change == null)) {
      _lon = next.centerLon;
      _lat = next.centerLat.clamp(-42, 52);
      _refresh = true;
    }
    _change = scope?.change;
    _layout = next;
    _still = MediaQuery.disableAnimationsOf(context) || _change != null;
    _sync();
  }

  @override
  void didUpdateWidget(GlobeScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.connecting != oldWidget.connecting ||
        widget.active != oldWidget.active ||
        widget.region != oldWidget.region ||
        widget.mode != oldWidget.mode ||
        widget.delay != oldWidget.delay) {
      _sync();
    }
  }

  void _sync() {
    if (widget.active &&
        !_direct &&
        widget.region != _region &&
        !(widget.connecting && widget.region == null)) {
      _refresh = true;
      _progress.value = 0;
      _region = widget.region;
      final target = irisCountries[_region];
      if (_change == null && target != null && (_lon - target.$1).abs() > 65) {
        _lon = target.$1;
        _lat = target.$2.clamp(-42, 52);
      }
      _resume = _watch.elapsedMilliseconds + GlobeMotion.resume.inMilliseconds;
    }
    final show = widget.active && !_direct;
    if (_still) {
      _progress.value = show ? 1 : 0;
      _coast.stop();
    } else if (show) {
      _progress.forward();
    } else {
      _progress.reverse();
    }
    if (_moving) {
      _last = _watch.elapsedMilliseconds;
      if (!_clock.isAnimating) _clock.repeat();
      _flow.repeat(
        period: Duration(
          milliseconds: _slow
              ? 7100
              : _global
              ? 1920
              : 2560,
        ),
      );
      _breath.repeat(
        reverse: true,
        period: Duration(
          milliseconds: _slow
              ? 6750
              : _global
              ? 3700
              : 4800,
        ),
      );
    } else {
      _clock.stop();
      _flow.value = 0;
      _breath.value = 0;
    }
  }

  void _tick() {
    final now = _watch.elapsedMilliseconds;
    if (_drag || _coast.isAnimating || now < _resume) {
      _last = now;
      return;
    }
    final step =
        (now - _last).clamp(0, 250) *
        (_slow
            ? .42
            : _global
            ? 1.15
            : _direct
            ? .35
            : .72) /
        1000;
    if (step < GlobeMotion.threshold) return;
    _last = now;
    _lon = (_lon + step + 180) % 360 - 180;
    _publish();
  }

  GlobeKey _key(int pixels, int ink) => (
    longitude: _lon,
    latitude: _lat,
    density: _light || _drag || _coast.isAnimating
        ? GlobeDensity.sparse
        : GlobeDensity.values[(_layout!.dotDensity - 1).clamp(0, 2)],
    pixels: pixels,
    ink: ink,
  );
  void _publish() {
    _view!.value = _key(_texture.pixels, _texture.ink);
  }

  void _end(double velocity) {
    _drag = false;
    _resume = _watch.elapsedMilliseconds + GlobeMotion.resume.inMilliseconds;
    if (_still) {
      _lat = _lat.clamp(-42, 52);
      _change?.call(
        _layout!.copyWith(centerLon: (_lon + 180) % 360 - 180, centerLat: _lat),
      );
      setState(() {
        _refresh = true;
      });
      return;
    }
    _velocity = velocity;
    _start = _lon;
    _from = _lat;
    _coast.forward(from: 0).whenComplete(() {
      if (mounted) {
        setState(() {
          _refresh = true;
        });
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _coast.addListener(() {
      final t = _coast.value * GlobeMotion.coast.inMilliseconds / 1000;
      _lon = _start + _velocity * (1 - math.exp(-3.8 * t)) / 3.8;
      _lat =
          _from +
          (_from.clamp(-42, 52) - _from) *
              Curves.easeOut.transform(
                (t * 1000 / GlobeMotion.settle.inMilliseconds).clamp(0, 1),
              );
      _publish();
    });
  }

  @override
  void dispose() {
    _clock.dispose();
    _flow.dispose();
    _coast.dispose();
    _progress.dispose();
    _breath.dispose();
    _view?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.ink.computeLuminance() > .5;
    final ink = widget.ink;
    final accent = _direct || !widget.active
        ? ink
        : Color.lerp(
            ink,
            _slow ? const Color(0xffb9c0c8) : const Color(0xff7fa6ae),
            dark ? .8 : .58,
          )!;
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest.shortestSide;
        if (size <= 0) return const SizedBox.shrink();
        final key = _key(
          (size * MediaQuery.devicePixelRatioOf(context)).ceil(),
          Color.lerp(ink, accent, _global ? .65 : .23)!.toARGB32(),
        );
        if (_view == null ||
            (!_drag &&
                !_coast.isAnimating &&
                (_refresh ||
                    key.density != _texture.density ||
                    key.ink != _texture.ink ||
                    key.pixels != _texture.pixels))) {
          _refresh = false;
          _texture = key;
          _view ??= ValueNotifier(key);
          _view!.value = key;
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            ClipRect(
              child: AnimatedSlide(
                duration: _still ? Duration.zero : GlobeMotion.expand,
                curve: Curves.easeOut,
                offset: _layout!.limb
                    ? Offset(size * .39 / box.maxWidth, 0)
                    : Offset.zero,
                child: Center(
                  child: SizedBox.square(
                    dimension: size,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (_) {
                        _coast.stop();
                        _drag = true;
                      },
                      onPanUpdate: (d) {
                        _lon -= d.delta.dx * 120 / size;
                        final dy = d.delta.dy * 120 / size;
                        _lat +=
                            dy *
                            ((_lat > 52 && dy > 0 || _lat < -42 && dy < 0)
                                ? .34
                                : 1);
                        _publish();
                      },
                      onPanCancel: () => _end(0),
                      onPanEnd: (d) =>
                          _end(-d.velocity.pixelsPerSecond.dx * 120 / size),
                      child: AnimatedScale(
                        scale:
                            (_layout!.limb ? 1.49 : 1.0) *
                            (_global && widget.active ? 1.018 : 1),
                        duration: _still ? Duration.zero : GlobeMotion.expand,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Opacity(
                              opacity:
                                  ((widget.active ? .78 : .35) /
                                          _layout!.fogIntensity.clamp(
                                            .55,
                                            1.35,
                                          ))
                                      .clamp(0, 1),
                              child: GlobeTexture(
                                texture: _texture,
                                view: _view!,
                                breath: _breath,
                              ),
                            ),
                            if (_change != null)
                              TweenAnimationBuilder<double>(
                                tween: Tween(begin: -.24, end: 0),
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
                                    ? Duration.zero
                                    : GlobeMotion.settle,
                                curve: Curves.easeOut,
                                builder: (_, v, child) =>
                                    Transform.rotate(angle: v, child: child),
                                child: CustomPaint(painter: _Ticks(ink)),
                              ),
                            if (widget.region case final region?)
                              ValueListenableBuilder<GlobeKey>(
                                valueListenable: _view!,
                                builder: (context, key, child) {
                                  final country = irisCountries[region];
                                  if (country == null) {
                                    return const SizedBox.shrink();
                                  }
                                  final p = GlobeView(
                                    key.longitude,
                                    key.latitude,
                                  ).project(globePoint(country.$1, country.$2));
                                  if (p.z <= 0) return const SizedBox.shrink();
                                  return Align(
                                    alignment: Alignment(p.x * .94, p.y * .94),
                                    child: Transform.translate(
                                      offset: const Offset(18, -40),
                                      child: child,
                                    ),
                                  );
                                },
                                child: Text(
                                  region,
                                  style: TextStyle(
                                    decoration: TextDecoration.none,
                                    fontSize: 11,
                                    color: ink,
                                  ),
                                ),
                              ),
                            RepaintBoundary(
                              child: CustomPaint(
                                painter: _OrbitPainter(
                                  _view!,
                                  _progress,
                                  _flow,
                                  _region,
                                  _global,
                                  _slow,
                                  _seeking,
                                  accent,
                                  widget.active,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (widget.surface case final surface?)
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        surface,
                        surface.withValues(alpha: 0),
                        surface.withValues(alpha: 0),
                        surface,
                      ],
                      stops: const [0, .17, .78, 1],
                    ),
                  ),
                ),
              ),
            if (widget.hudText case final label?)
              Positioned(
                top: 12,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Center(
                    child: Text(
                      label,
                      style: TextStyle(
                        decoration: TextDecoration.none,
                        fontSize: 11,
                        letterSpacing: 1.2,
                        color: ink,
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
}

class _OrbitPainter extends CustomPainter {
  _OrbitPainter(
    this.view,
    this.progress,
    this.flow,
    String? region,
    this.global,
    this.slow,
    this.seeking,
    this.color,
    this.active,
  ) : route = globeRoute(region, global),
      signature = Orbit.forRegion(region),
      super(repaint: Listenable.merge([view, progress, flow]));
  final ValueNotifier<GlobeKey> view;
  final Animation<double> progress, flow;
  final List<GlobeDot> route;
  final Orbit signature;
  final bool global, slow, seeking, active;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final camera = GlobeView(view.value.longitude, view.value.latitude);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.width / 390);
    Offset? point(GlobeDot dot) {
      final p = camera.project(dot);
      return p.z > 0 ? Offset(184 * p.x, 184 * p.y) : null;
    }

    final pen = Paint()
      ..color = color
      ..strokeWidth = 1.35;
    final origin = point(localAnchor);
    if (active && origin != null) canvas.drawCircle(origin, 3, pen);
    final phase = flow.value;
    if (global && active) {
      Offset? prev;
      for (var i = 0; i <= 90; i++) {
        final p = point(globePoint(i * 4, 0));
        if (p != null && prev != null) {
          canvas.drawLine(prev, p, pen..color = color.withValues(alpha: .2));
        }
        prev = p;
      }
      pen.color = color;
    }
    if (seeking) {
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
    if (route.isNotEmpty && progress.value > 0) {
      final pts = route.map(point).toList();
      final n = (44 * Curves.easeOut.transform(progress.value)).round();
      for (var i = 1; i <= n; i++) {
        final p = pts[i - 1], q = pts[i];
        if (p == null || q == null || seeking && i % 4 < 2) continue;
        canvas.drawLine(p, q, pen);
        if (signature == Orbit.taipei) {
          canvas.drawLine(p.translate(3, 0), q.translate(3, 0), pen);
        }
      }
      final count = global ? 2 : signature.lights;
      for (var i = 0; i < count; i++) {
        final t =
            ((slow ? phase + .024 * math.sin(phase * 12 * math.pi) : phase) +
                i / count) %
            1;
        final p = pts[(n * t).round()];
        if (p != null) {
          canvas.drawCircle(p, 2.5, pen..style = PaintingStyle.fill);
        }
      }
      final end = pts.last;
      if (end != null && n == 44) {
        canvas.drawCircle(end, 3, pen..style = PaintingStyle.fill);
        pen.style = PaintingStyle.stroke;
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
          final rect = Rect.fromCircle(center: end, radius: 6 + 10 * t);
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
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OrbitPainter oldDelegate) => true;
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
