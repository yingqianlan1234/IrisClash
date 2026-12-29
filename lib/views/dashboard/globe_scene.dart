import 'dart:math' as math;

import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/config.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:fl_clash/widgets/active_polling.dart';
import 'package:flutter/widgets.dart';

import 'globe_calibration.dart';
import 'globe_geometry.dart';
import 'globe_frames.dart';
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
  static const grow = Duration(milliseconds: 520);
  static const retreat = Duration(milliseconds: 420);
  static const coast = Duration(milliseconds: 1000);
  static const decay = 3.3;
  static final endSpeed = math.exp(-decay * coast.inMilliseconds / 1000);
  static const settle = Duration(milliseconds: 420);
  static const expand = Duration(milliseconds: 440);
  static const slowDelay = 600;
}

class GlobeScene extends StatelessWidget {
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
  Widget build(BuildContext context) =>
      GlobeScrollGate(child: RepaintBoundary(child: _Scene(this)));
}

class _Scene extends StatefulWidget {
  const _Scene(this.data);
  final GlobeScene data;
  @override
  State<_Scene> createState() => _SceneState();
}

class _SceneState extends State<_Scene> with TickerProviderStateMixin {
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
  double _turnLon = 0, _turnLat = 0, _deltaLon = 0, _deltaLat = 0;
  late final _flow = AnimationController(vsync: this);
  late final _progress = AnimationController(
    vsync: this,
    duration: GlobeMotion.grow,
    reverseDuration: GlobeMotion.retreat,
  );
  late final _coast = AnimationController(
    vsync: this,
    duration: GlobeMotion.coast,
  );
  bool _light = false;
  bool _still = true, _drag = false;
  double _lon = 108, _lat = 16, _velocity = 0, _start = 0, _from = 0;
  late final _frames = GlobeFrames([_progress, _lock, _ripple, _flow]);
  ValueNotifier<GlobeKey>? _view;
  late GlobeKey _texture;
  IrisGlobeLayout? _layout;
  ValueChanged<IrisGlobeLayout>? _change;
  bool _refresh = true;
  String? _region;
  late _OrbitGeometry _geometry = _OrbitGeometry(_region, _global);
  bool get _direct => widget.data.mode == Mode.direct;
  bool get _global => widget.data.mode == Mode.global;
  bool get _slow =>
      !_direct && (widget.data.delay ?? 0) >= GlobeMotion.slowDelay;
  bool get _seeking =>
      widget.data.active && widget.data.link != GlobeLink.normal;
  bool get _moving => widget.data.active && !_still && !_light;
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
    _still =
        MediaQuery.disableAnimationsOf(context) ||
        _change != null ||
        !isPageActiveOf(context);
    _sync();
  }

  @override
  void didUpdateWidget(_Scene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.data.active != oldWidget.data.active && !_still && !_light) {
      _ripple.forward(from: 0);
      _progress.reverseDuration = CoreMotion.disconnect;
    }
    if (widget.data.link != oldWidget.data.link ||
        widget.data.active != oldWidget.data.active ||
        widget.data.region != oldWidget.data.region ||
        widget.data.mode != oldWidget.data.mode ||
        widget.data.delay != oldWidget.data.delay) {
      _sync();
    }
  }

  void _sync() {
    if (widget.data.active &&
        !_direct &&
        widget.data.region != _region &&
        !(_seeking && widget.data.region == null)) {
      _refresh = true;
      _progress.value = 0;
      _region = widget.data.region;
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
    }
    final show = widget.data.active && !_direct;
    if (_still || _light) _ripple.value = 1;
    if (!show || _still || _light) {
      if (_turn.isAnimating || _coast.isAnimating) _refresh = true;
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
    if (_moving && (_seeking || (show && irisCountries.containsKey(_region)))) {
      _flow.repeat(
        period: Duration(
          milliseconds: _slow
              ? 7100
              : _global
              ? 1920
              : 2560,
        ),
      );
    } else {
      _flow.stop();
    }
  }

  GlobeKey _key(int pixels, int ink) => (
    longitude: _lon,
    latitude: _lat,
    density: GlobeDensity.values[(_layout!.dotDensity - 1).clamp(0, 2)],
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
    _view!.value = _key(_texture.pixels, _texture.ink);
  }

  double _dragLatitude(double latitude, double delta) {
    final next = latitude + delta;
    final edge = next.clamp(-42.0, 52.0);
    final excess = next - edge;
    if (excess * delta <= 0) return next;
    const scale = 18.0;
    final over = math.max(0.0, (latitude - edge) * excess.sign);
    final distance = excess.abs() - over;
    // Integrate scale / (scale + overshoot) across the whole pointer delta.
    final base = scale + over;
    final end = math.sqrt(base * base + 2 * scale * distance);
    final gain = 2 * scale / (base + end);
    return edge + excess.sign * (over + distance * gain);
  }

  void _end(double velocity) {
    _drag = false;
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
      final duration = GlobeMotion.coast.inMilliseconds / 1000;
      const decay = GlobeMotion.decay;
      final t = _coast.value * duration;
      final travel = (1 - math.exp(-decay * t)) / decay;
      final tail = GlobeMotion.endSpeed * t * _coast.value / 2;
      _lon = _start + _velocity * (travel - tail);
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
    _frames.dispose();
    _ripple.dispose();
    _turn.dispose();
    _lock.dispose();
    _flow.dispose();
    _coast.dispose();
    _progress.dispose();
    _view?.dispose();
    super.dispose();
  }

  Color _accent(Color ink) {
    final dark = ink.computeLuminance() > .5;
    if (_direct || !widget.data.active) return ink;
    return _slow
        ? Color(dark ? 0xFFF59E0B : 0xFFB45309)
        : Color(dark ? 0xFF609BFF : 0xFF2563EB);
  }

  @override
  Widget build(BuildContext context) {
    final ink = widget.data.ink;
    final accent = _accent(ink);
    return LayoutBuilder(
      builder: (context, box) {
        final wide = MediaQuery.sizeOf(context).width >= 840;
        final scheme = context.colorScheme;
        final size = math.min(
          box.maxWidth - (wide ? 32 : 48),
          math.min(
            wide ? 304.0 : double.infinity,
            box.maxHeight - (wide ? 36 : 24),
          ),
        );
        final hudY = box.maxHeight / 2 - (wide ? 6 : 4) - 24;
        final clearance = size / 2 + 12;
        final rim = math.sqrt(
          math.max(0.0, clearance * clearance - hudY * hudY),
        );
        final right = box.maxWidth / 2 - (wide ? 4 : 8);
        final shift = _layout!.limb
            ? math.max(
                0.0,
                math.min((box.maxWidth - size) / 2 - 16, right - rim - 100),
              )
            : 0.0;
        final hudWidth = (right - shift - rim).clamp(24.0, 146.0);
        final hud = Rect.fromLTWH(right - shift - hudWidth, hudY, hudWidth, 24);
        if (_geometry.region != _region || _geometry.global != _global) {
          _geometry = _OrbitGeometry(_region, _global);
        }
        final route = widget.data.region == _region
            ? _geometry.route
            : globeRoute(widget.data.region, _global);
        if (size <= 0) return const SizedBox.shrink();
        final key = _key(
          (size * MediaQuery.devicePixelRatioOf(context)).ceil().clamp(
            1,
            GlobeTexture.maxPixels,
          ),
          ink.toARGB32(),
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
        final calibrating = _change != null;
        final reading = GlobeScope.of(context)?.reading;
        void start(DragStartDetails details) {
          _turn.stop();
          _coast.stop();
          _drag = true;
        }

        void rotate(DragUpdateDetails details) {
          _lon -= details.delta.dx * 120 / size;
          final dy = details.delta.dy * 120 / size;
          _lat = _dragLatitude(_lat, dy);
          _publish();
          reading?.value = ((_lon + 180) % 360 - 180, _lat);
        }

        void cancel() {
          if (_drag) _end(0);
        }

        void end(DragEndDetails details) =>
            _end(-details.velocity.pixelsPerSecond.dx * 120 / size);
        return Stack(
          fit: StackFit.expand,
          children: [
            ClipRect(
              child: AnimatedSlide(
                duration: _still ? Duration.zero : GlobeMotion.expand,
                curve: Curves.easeOut,
                offset: Offset(shift / box.maxWidth, 0),
                child: Center(
                  child: SizedBox.square(
                    dimension: size,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: calibrating ? start : null,
                      onPanUpdate: calibrating ? rotate : null,
                      onPanCancel: calibrating ? cancel : null,
                      onPanEnd: calibrating ? end : null,
                      onHorizontalDragStart: calibrating ? null : start,
                      onHorizontalDragUpdate: calibrating ? null : rotate,
                      onHorizontalDragCancel: calibrating ? null : cancel,
                      onHorizontalDragEnd: calibrating ? null : end,
                      child: _layers(context, ink, accent, route, size, hud),
                    ),
                  ),
                ),
              ),
            ),
            if (widget.data.hudText case final label?)
              Positioned(
                bottom: wide ? 6 : 4,
                right: wide ? 4 : 8,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: scheme.irisSurface.withValues(alpha: .88),
                      shape: AppShape.all(_hudRadius).copyWith(
                        side: BorderSide(color: scheme.irisLineSurface),
                      ),
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: hudWidth,
                        maxHeight: 24,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            style: AppTextStyle.caption2
                                .of(context)
                                .toTabular
                                .copyWith(
                                  color: scheme.irisInk2,
                                  letterSpacing: .6,
                                  fontWeight: FontWeight.w500,
                                ),
                          ),
                        ),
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

  Widget _layers(
    BuildContext context,
    Color ink,
    Color accent,
    List<GlobeDot> route,
    double size,
    Rect hud,
  ) => Stack(
    fit: StackFit.expand,
    children: [
      RepaintBoundary(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_change != null) ...[
              FractionallySizedBox(
                widthFactor: 368 / 390,
                heightFactor: 368 / 390,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      focal: const Alignment(-.19, -.39),
                      colors: ink.computeLuminance() > .5
                          ? const [
                              Color(0xFF1A1A1A),
                              Color(0x8C242424),
                              Color(0x333A3A3A),
                            ]
                          : const [
                              Color(0xFFEFEFEF),
                              Color(0x8CE4E4E4),
                              Color(0x33CFCFCF),
                            ],
                      stops: const [0, .77, 1],
                    ),
                  ),
                ),
              ),
              IrisSwitcher(
                fill: true,
                duration: IrisMotion.peer,
                reverseDuration: IrisMotion.peer,
                switchInCurve: Curves.linear,
                child: GlobeTexture(
                  key: ValueKey(_texture.density),
                  texture: _texture,
                  view: _view!,
                  calibrating: true,
                ),
              ),
            ] else
              GlobeTexture(
                texture: _texture,
                view: _view!,
                opacity:
                    ((widget.data.active ? .78 : .35) /
                            _layout!.fogIntensity.clamp(.55, 1.35))
                        .clamp(0, 1),
              ),
            if (widget.data.surface case final surface?)
              GlobeFog(
                surface: surface,
                limb: _layout!.limb,
                intensity: _change == null
                    ? null
                    : _layout!.fogIntensity.clamp(.55, 1.35),
              ),
          ],
        ),
      ),
      if (_change != null)
        TweenAnimationBuilder<double>(
          tween: Tween(begin: -.24, end: 0),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : IrisMotion.expand,
          curve: Curves.easeOut,
          builder: (_, v, child) => Transform.rotate(angle: v, child: child),
          child: CustomPaint(painter: _Ticks(ink)),
        ),
      RepaintBoundary(
        child: CustomPaint(
          key: const ValueKey('globe-track'),
          painter: _OrbitTrack(
            _geometry,
            _view!,
            _progress,
            widget.data.active,
            widget.data.active && widget.data.link == GlobeLink.reconnecting,
            accent,
          ),
        ),
      ),
      RepaintBoundary(
        child: CustomPaint(
          key: ValueKey(widget.data.link),
          painter: _OrbitPainter(
            _frames,
            _view!,
            _progress,
            _lock,
            _ripple,
            _flow,
            _geometry,
            _slow,
            widget.data.link,
            accent,
            widget.data.active,
          ),
        ),
      ),
      if (widget.data.region case final region?)
        _regionLabel(context, region, ink, route, size, hud),
    ],
  );

  static const _hudRadius = 6.0, _codeRadius = 5.0;
  Widget _regionLabel(
    BuildContext context,
    String region,
    Color ink,
    List<GlobeDot> route,
    double size,
    Rect hud,
  ) {
    if (region.length != 2 || route.isEmpty) return const SizedBox.shrink();
    final scheme = context.colorScheme;
    final style = AppTextStyle.caption2
        .of(context, emphasized: true)
        .toTabular
        .copyWith(color: ink);
    final painter = TextPainter(
      text: TextSpan(text: region, style: style),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: TextDirection.ltr,
    )..layout();
    final width = math.max(28.0, painter.width + 10);
    painter.dispose();
    return ValueListenableBuilder<GlobeKey>(
      valueListenable: _view!,
      builder: (context, key, child) {
        final camera = GlobeView(key.longitude, key.latitude);
        final exit = camera.project(route.last);
        final placement = _labelPlacement(camera, route, size, width, hud);
        if (placement == null) return const SizedBox.shrink();
        return AnimatedOpacity(
          opacity: exit.z <= .12 ? 0 : 1,
          duration: _still ? Duration.zero : const Duration(milliseconds: 150),
          child: CustomPaint(
            painter: placement.$2 == null
                ? null
                : _Leader(
                    Offset(exit.x, exit.y) * (size * 184 / 390),
                    placement.$2!,
                    scheme.irisInk3.withValues(alpha: .35),
                  ),
            child: Center(
              child: Transform.translate(offset: placement.$1, child: child),
            ),
          ),
        );
      },
      child: Container(
        width: width,
        height: 18,
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        decoration: ShapeDecoration(
          color: scheme.irisCanvas.withValues(alpha: .90),
          shape: AppShape.all(
            _codeRadius,
          ).copyWith(side: BorderSide(color: scheme.irisLineSurface)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(region, style: style),
        ),
      ),
    );
  }
}
