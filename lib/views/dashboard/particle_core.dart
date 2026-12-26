import 'dart:ui' show lerpDouble;
import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'globe_calibration.dart';

abstract final class CoreMotion {
  static const connect = Duration(milliseconds: 960);
  static const disconnect = Duration(milliseconds: 460);
  static const press = Duration(milliseconds: 120);
  static const breath = Duration(milliseconds: 6400);
}

class ParticleCore extends StatefulWidget {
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
  State<ParticleCore> createState() => _ParticleCoreState();
}

class _ParticleCoreState extends State<ParticleCore>
    with TickerProviderStateMixin {
  late final _phase = AnimationController(
    vsync: this,
    value: widget.running ? 1 : 0,
    duration: CoreMotion.connect,
    reverseDuration: CoreMotion.disconnect,
  );
  late final _spin = AnimationController(
    vsync: this,
    duration: CoreMotion.breath * 9,
  );
  bool _still = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    final light = GlobeScope.of(context)?.light ?? false;
    _phase.duration = light
        ? const Duration(milliseconds: 520)
        : CoreMotion.connect;
    _phase.reverseDuration = light
        ? const Duration(milliseconds: 240)
        : CoreMotion.disconnect;
    if (_still || light) {
      _spin.value = 0;
      _phase.value = widget.running ? 1 : 0;
    } else if (!_spin.isAnimating) {
      _spin.repeat();
    }
  }

  @override
  void didUpdateWidget(ParticleCore oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.running == widget.running) return;
    if (_still) {
      _phase.value = widget.running ? 1 : 0;
    } else if (widget.running) {
      _phase.forward();
    } else {
      _phase.reverse();
    }
  }

  @override
  void dispose() {
    _phase.dispose();
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: const Size.square(68),
      painter: _Particles(
        _phase,
        _spin,
        widget.ink,
        widget.accent,
        widget.emphasis,
      ),
    ),
  );
}

class _Particles extends CustomPainter {
  _Particles(this.phase, this.spin, this.ink, this.accent, this.emphasis)
    : super(repaint: Listenable.merge([phase, spin]));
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
      ..shader = RadialGradient(
        colors: [
          tone.withValues(alpha: .14 + .3 * t + emphasis),
          tone.withValues(alpha: 0),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawCircle(center, 34, paint);
    paint.shader = null;
    for (var i = 0; i < 48; i++) {
      final ring = i % 3;
      final radius =
          lerpDouble(15 + ring * 6.0, 5 + ring * 5.5, t)! +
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
          ..color = tone.withValues(alpha: .5 * math.sin(math.pi * lock).abs());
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
