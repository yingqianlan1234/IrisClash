import 'dart:math' as math;

import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/config.dart';
import 'package:flutter/widgets.dart';

import 'globe_calibration.dart';
import 'globe_geometry.dart';
import 'globe_texture.dart';
import 'particle_core.dart';

part 'globe_orbit.dart';

enum GlobeLink { normal, reconnecting, probing }

GlobeLink globeLink({
  required bool active,
  required bool retrying,
  required bool connected,
  required bool probing,
}) {
  if (!active) return GlobeLink.normal;
  if (retrying) return GlobeLink.reconnecting;
  return connected && probing ? GlobeLink.probing : GlobeLink.normal;
}

abstract final class GlobeMotion {
  static const turn = Duration(milliseconds: 320);
  static const lock = Duration(milliseconds: 520);
  static const ripple = Duration(milliseconds: 540);
  static const drift = Duration(milliseconds: 5750);
  static const frameMicros = 1000000 ~/ 30;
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
    this.link = GlobeLink.normal,
    this.hudText,
    this.surface,
  });
  final bool active;
  final GlobeLink link;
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
  late final _ripple = AnimationController(
    vsync: this,
    duration: GlobeMotion.ripple,
    value: 1,
  );
  late final _turn = AnimationController(
    vsync: this,
    duration: GlobeMotion.turn,
  );
  late final _lock = AnimationController(
    vsync: this,
    duration: GlobeMotion.lock,
    value: 1,
  );
  late final _drift = AnimationController(
    vsync: this,
    duration: GlobeMotion.drift,
  );
  double _turnLon = 0, _turnLat = 0, _deltaLon = 0, _deltaLat = 0;
  int _sampleTime = 0;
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
  bool get _seeking => widget.active && widget.link != GlobeLink.normal;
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
      _turn.stop();
      _coast.stop();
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
    if (widget.active != oldWidget.active && !_still && !_light) {
      _ripple.forward(from: 0);
      _progress.reverseDuration = CoreMotion.disconnect;
    }
    if (widget.link != oldWidget.link ||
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
        !(_seeking && widget.region == null)) {
      _refresh = true;
      _progress.value = 0;
      _region = widget.region;
      _turn.stop();
      if (_change == null && !_drag && irisCountries.containsKey(_region)) {
        final (lon, lat) = orbitFocus(_region!);
        final remote =
            longitudeDelta(_lon, irisCountries[_region]!.$1).abs() > 65;
        if (_view != null || remote) {
          _coast.stop();
          if (_still || _light || _view == null) {
            _lon = lon;
            _lat = lat;
          } else {
            _turnLon = _lon;
            _turnLat = _lat;
            _deltaLon = longitudeDelta(_lon, lon);
            _deltaLat = lat - _lat;
            _turn.forward(from: 0).whenComplete(_settled);
          }
        }
      }
      _resume = _watch.elapsedMilliseconds + GlobeMotion.resume.inMilliseconds;
    }
    final show = widget.active && !_direct;
    if (_still || _light) _ripple.value = 1;
    if (!show || _still || _light) {
      _turn.stop();
      _lock.value = 1;
    }
    if (_still || _light) {
      _progress.value = show ? 1 : 0;
      _coast.stop();
    } else if (show) {
      if (!_progress.isCompleted &&
          _progress.status != AnimationStatus.forward) {
        _progress.forward().whenComplete(() {
          if (mounted && _moving && !_seeking && _region != null) {
            _lock.forward(from: 0);
          }
        });
      }
    } else {
      _progress.reverse();
    }
    if (_moving) {
      _last = _watch.elapsedMilliseconds;
      if (!_clock.isAnimating) _clock.repeat();
      if (!_drift.isAnimating) _drift.repeat(reverse: true);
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
      _drift.value = 0;
      _flow.value = 0;
      _breath.value = 0;
    }
  }

  void _tick() {
    final now = _watch.elapsedMilliseconds;
    if (_drag || _turn.isAnimating || _coast.isAnimating || now < _resume) {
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
    density: _light || _drag || _turn.isAnimating || _coast.isAnimating
        ? GlobeDensity.sparse
        : GlobeDensity.values[(_layout!.dotDensity - 1).clamp(0, 2)],
    pixels: pixels,
    ink: ink,
  );
  void _settled() {
    if (mounted) {
      setState(() {
        _refresh = true;
      });
    }
  }

  void _publish() {
    if (_drag || _coast.isAnimating || _turn.isAnimating) {
      final now = _watch.elapsedMicroseconds;
      if (now - _sampleTime < GlobeMotion.frameMicros) return;
      _sampleTime = now;
    }
    _view!.value = _key(_texture.pixels, _texture.ink);
  }

  void _end(double velocity) {
    _drag = false;
    _resume = _watch.elapsedMilliseconds + GlobeMotion.resume.inMilliseconds;
    if (_still || _light) {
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
    _coast.forward(from: 0).whenComplete(_settled);
  }

  @override
  void initState() {
    super.initState();
    _turn.addListener(() {
      final t = Curves.easeInOut.transform(_turn.value);
      _lon = _turnLon + _deltaLon * t;
      _lat = _turnLat + _deltaLat * t;
      _publish();
    });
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
    _ripple.dispose();
    _turn.dispose();
    _lock.dispose();
    _drift.dispose();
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
        final horizon = HorizonGeometry(box.biggest);
        final route = globeRoute(widget.region, _global);
        if (size <= 0) return const SizedBox.shrink();
        final key = _key(
          (size * MediaQuery.devicePixelRatioOf(context)).ceil(),
          Color.lerp(ink, accent, _global ? .65 : .23)!.toARGB32(),
        );
        if (_view == null ||
            (!_drag &&
                !_turn.isAnimating &&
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
                    ? Offset(horizon.shift / box.maxWidth, 0)
                    : Offset.zero,
                child: Center(
                  child: SizedBox.square(
                    dimension: size,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (_) {
                        _turn.stop();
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
                            (_layout!.limb ? horizon.scale : 1.0) *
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
                                drift: _drift,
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
                            if (_layout!.limb && widget.surface != null)
                              IgnorePointer(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: RadialGradient(
                                      center: const Alignment(-1, 0),
                                      radius: .85,
                                      colors: [
                                        widget.surface!,
                                        widget.surface!.withValues(alpha: 0),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            if (widget.surface case final surface?
                                when !_layout!.limb)
                              IgnorePointer(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: RadialGradient(
                                      center: const Alignment(0, -.24),
                                      radius: .42,
                                      colors: [
                                        surface.withValues(alpha: .78),
                                        surface.withValues(alpha: 0),
                                      ],
                                    ),
                                  ),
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
                            RepaintBoundary(
                              child: CustomPaint(
                                key: ValueKey(widget.link),
                                painter: _OrbitPainter(
                                  _view!,
                                  _progress,
                                  _lock,
                                  _ripple,
                                  _flow,
                                  _region,
                                  _global,
                                  _slow,
                                  widget.link,
                                  accent,
                                  widget.active,
                                ),
                              ),
                            ),
                            if (widget.region case final region?)
                              ValueListenableBuilder<GlobeKey>(
                                valueListenable: _view!,
                                builder: (context, key, child) {
                                  final country = irisCountries[region];
                                  if (country == null) {
                                    return const SizedBox.shrink();
                                  }
                                  final camera = GlobeView(
                                    key.longitude,
                                    key.latitude,
                                  );
                                  final exit = camera.project(
                                    globePoint(country.$1, country.$2),
                                  );
                                  if (exit.z <= 0) {
                                    return const SizedBox.shrink();
                                  }
                                  return Center(
                                    child: Transform.translate(
                                      offset: globeLabelOffset(
                                        camera,
                                        route,
                                        size,
                                      ),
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
                          ],
                        ),
                      ),
                    ),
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
