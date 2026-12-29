import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fl_clash/widgets/active_polling.dart';
import 'package:flutter/widgets.dart';

import 'globe_calibration.dart';
import 'globe_frames.dart';

abstract final class CoreMotion {
  static const connect = Duration(milliseconds: 960);
  static const disconnect = Duration(milliseconds: 460);
  static const press = Duration(milliseconds: 120);
  static const breath = Duration(milliseconds: 6400);
}

class ParticleCore extends StatelessWidget {
  const ParticleCore({
    super.key,
    required this.running,
    required this.ink,
    required this.accent,
    required this.emphasis,
  });
  final bool running;
  final Color ink, accent;
  final double emphasis;
  @override
  Widget build(BuildContext context) => GlobeScrollGate(child: _Core(this));
}

class _Core extends StatefulWidget {
  const _Core(this.data);
  final ParticleCore data;
  @override
  State<_Core> createState() => _ParticleCoreState();
}

class _ParticleCoreState extends State<_Core> with TickerProviderStateMixin {
  late final _phase = AnimationController(
    vsync: this,
    value: widget.data.running ? 1 : 0,
    duration: CoreMotion.connect,
    reverseDuration: CoreMotion.disconnect,
  );
  late final _spin = AnimationController(
    vsync: this,
    duration: CoreMotion.breath * 9,
  );
  late final _halo = _bakeHalo();
  ui.Image _bakeHalo() {
    const rect = Rect.fromLTWH(0, 0, 68, 68);
    final recorder = ui.PictureRecorder();
    final paint = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xffffffff), Color(0x00ffffff)],
      ).createShader(rect);
    Canvas(recorder).drawRect(rect, paint);
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(68, 68);
    } finally {
      picture.dispose();
    }
  }

  late final _frames = GlobeFrames([_phase, _spin]);
  bool _still = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still =
        MediaQuery.disableAnimationsOf(context) ||
        !isPageActiveOf(context) ||
        GlobeScope.of(context)?.change != null;
    final light = GlobeScope.of(context)?.light ?? false;
    _phase.duration = light
        ? const Duration(milliseconds: 520)
        : CoreMotion.connect;
    _phase.reverseDuration = light
        ? const Duration(milliseconds: 240)
        : CoreMotion.disconnect;
    if (_still || light) {
      if (light || MediaQuery.disableAnimationsOf(context)) {
        _spin.value = 0;
      } else {
        _spin.stop();
      }
      _phase.value = widget.data.running ? 1 : 0;
    } else if (!_spin.isAnimating) {
      _spin.repeat();
    }
  }

  @override
  void didUpdateWidget(_Core oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data.running == widget.data.running) return;
    if (_still) {
      _phase.value = widget.data.running ? 1 : 0;
    } else if (widget.data.running) {
      _phase.forward();
    } else {
      _phase.reverse();
    }
  }

  @override
  void dispose() {
    _halo.dispose();
    _frames.dispose();
    _phase.dispose();
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: const Size.square(68),
      painter: _Particles(
        _frames,
        _halo,
        _phase,
        _spin,
        widget.data.ink,
        widget.data.accent,
        widget.data.emphasis,
      ),
    ),
  );
}

class _Particles extends CustomPainter {
  _Particles(
    GlobeFrames frames,
    this.halo,
    this.phase,
    this.spin,
    this.ink,
    this.accent,
    this.emphasis,
  ) : super(repaint: frames);
  final ui.Image halo;
  final Animation<double> phase, spin;
  final Color ink, accent;
  final double emphasis;
  static final _golden = math.pi * (3 - math.sqrt(5));
  @override
  void paint(Canvas canvas, Size size) {
    final p = phase.value;
    final angle = spin.value * math.pi * 2;
    final t = Curves.easeInOut.transform(p);
    final center = size.center(Offset.zero);
    final tone = Color.lerp(ink, accent, t)!;
    final paint = Paint()
      ..colorFilter = ColorFilter.mode(
        tone.withValues(alpha: .14 + .3 * t + emphasis),
        BlendMode.srcIn,
      );
    canvas.drawImage(halo, center - const Offset(34, 34), paint);
    paint.colorFilter = null;
    for (var i = 0; i < 48; i++) {
      final ring = i % 3;
      final radius =
          ui.lerpDouble(15 + ring * 6.0, 5 + ring * 5.5, t)! +
          2 * math.sin(i * 7.1) +
          t * math.sin(9 * angle);
      final theta = i * _golden + angle + 1.3 * p * p * (1 + ring * .22);
      paint.color = (ring == 0 ? ink : tone).withValues(
        alpha: .62 + .18 * math.cos(i) + .18 * t,
      );
      canvas.drawCircle(
        center + Offset.fromDirection(theta, radius),
        .8 + .5 * (1 - ring / 2) + .45 * t,
        paint,
      );
    }
    canvas.drawCircle(center, 2.5, paint..color = ink);
    if (phase.status == AnimationStatus.forward) {
      for (var i = 0; i < 6; i++) {
        paint.color = tone.withValues(
          alpha: math.sin(math.pi * p) * (1 - i / 6),
        );
        canvas.drawCircle(
          center + Offset.fromDirection(6.28 * p - i * .1, 30),
          2 - i * .24,
          paint,
        );
      }
      if (p > .65) {
        final lock = (p - .65) / .35;
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Color(
            ink.computeLuminance() > .5 ? 0xFF609BFF : 0xFF2563EB,
          ).withValues(alpha: .5 * math.sin(math.pi * lock).abs());
        canvas.drawCircle(center, 32 - 12 * lock, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Particles oldDelegate) =>
      oldDelegate.ink != ink ||
      oldDelegate.accent != accent ||
      oldDelegate.emphasis != emphasis;
}
