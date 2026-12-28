import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import 'iris_motion.dart';
import 'iris_theme.dart';
import 'iris_tokens.dart';

class IrisApertureMark extends StatefulWidget {
  const IrisApertureMark({
    super.key,
    required this.active,
    this.size = IrisSpace.iconSlot,
  });

  final bool active;
  final double size;

  @override
  State<IrisApertureMark> createState() => _IrisApertureMarkState();
}

class _IrisApertureMarkState extends State<IrisApertureMark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: widget.active ? 1 : 0,
    duration: IrisMotion.slow,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.disableAnimations) {
      _controller.value = widget.active ? 1 : 0;
    }
  }

  @override
  void didUpdateWidget(IrisApertureMark oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      _controller.animateTo(
        widget.active ? 1 : 0,
        duration: context.motionDuration(IrisMotion.slow),
        curve: IrisMotion.springCurve,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          final bg = Color.lerp(scheme.irisWell, scheme.irisAccentTint, t)!;
          final outer = Color.lerp(scheme.irisInk3, scheme.irisAccent, t)!;
          final blade = Color.lerp(scheme.irisInk2, scheme.irisAccent, t)!;
          final core = Color.lerp(scheme.irisInk3, scheme.irisAccent, t)!;
          return SizedBox.square(
            dimension: widget.size,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: bg,
                shape: IrisRadius.iconShape(),
              ),
              child: Center(
                child: CustomPaint(
                  size: Size.square(widget.size * 0.68),
                  painter: _AperturePainter(
                    progress: t,
                    outerColor: outer,
                    bladeColor: blade,
                    coreColor: core,
                    coreAlpha: lerpDouble(0.45, 1.0, t)!,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class IrisApertureButton extends StatefulWidget {
  const IrisApertureButton({
    super.key,
    required this.active,
    required this.onTap,
    required this.semanticLabel,
    this.size = 56.0,
    this.activeColor,
  });

  final bool active;
  final VoidCallback onTap;
  final String semanticLabel;
  final double size;
  final Color? activeColor;

  @override
  State<IrisApertureButton> createState() => _IrisApertureButtonState();
}

class _IrisApertureButtonState extends State<IrisApertureButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: widget.active ? 1 : 0,
    duration: IrisMotion.slow,
  );
  bool _pressed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.disableAnimations) {
      _controller.value = widget.active ? 1 : 0;
    }
  }

  @override
  void didUpdateWidget(IrisApertureButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      _controller.animateTo(
        widget.active ? 1 : 0,
        duration: context.motionDuration(IrisMotion.slow),
        curve: IrisMotion.springCurve,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final accent = widget.activeColor ?? scheme.irisAccent;
    return Semantics(
      button: true,
      toggled: widget.active,
      label: widget.semanticLabel,
      child: Tooltip(
        message: widget.semanticLabel,
        child: PressRegion(
          onTap: widget.onTap,
          onPressChange: (down) {
            if (mounted) setState(() => _pressed = down);
          },
          child: AnimatedScale(
            scale: _pressed && !context.disableAnimations ? 0.93 : 1.0,
            duration: context.motionDuration(IrisMotion.fast),
            curve: IrisMotion.springCurve,
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final t = _controller.value;
                  final bg = Color.lerp(scheme.irisWell, accent, t)!;
                  final border = Color.lerp(
                    scheme.irisLineSurface,
                    accent,
                    t,
                  )!;
                  final stroke = Color.lerp(
                    scheme.irisInk2,
                    scheme.irisOnAccent,
                    t,
                  )!;
                  final core = Color.lerp(
                    scheme.irisInk3,
                    scheme.irisOnAccent,
                    t,
                  )!;
                  return SizedBox.square(
                    dimension: widget.size,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: bg,
                        shape: IrisRadius.pillShape(
                          side: BorderSide(color: border, width: 1),
                        ),
                      ),
                      child: Center(
                        child: CustomPaint(
                          size: Size.square(widget.size * 0.5),
                          painter: _AperturePainter(
                            progress: t,
                            outerColor: stroke,
                            bladeColor: stroke,
                            coreColor: core,
                            coreAlpha: lerpDouble(0.65, 1.0, t)!,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AperturePainter extends CustomPainter {
  const _AperturePainter({
    required this.progress,
    required this.outerColor,
    required this.bladeColor,
    required this.coreColor,
    required this.coreAlpha,
  });

  final double progress;
  final Color outerColor;
  final Color bladeColor;
  final Color coreColor;
  final double coreAlpha;

  static const _blades = [
    (Offset(12, 5.2), Offset(15.4, 11.0)),
    (Offset(17.8, 8.6), Offset(11.6, 9.5)),
    (Offset(17.8, 15.4), Offset(13.5, 11.4)),
    (Offset(12, 18.8), Offset(8.6, 13.0)),
    (Offset(6.2, 15.4), Offset(12.4, 14.5)),
    (Offset(6.2, 8.6), Offset(10.5, 12.6)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.shortestSide / 24.0;
    final center = size.center(Offset.zero);
    final outerPaint = Paint()
      ..color = outerColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 * unit;
    canvas.drawCircle(center, 9.0 * unit, outerPaint);

    final bladeScale = lerpDouble(1.06, 0.92, progress)!;
    final rotation = progress * (math.pi / 4);
    final bladePaint = Paint()
      ..color = bladeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4 * unit
      ..strokeCap = StrokeCap.round;

    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate(rotation)
      ..scale(bladeScale);
    for (final (a, b) in _blades) {
      canvas.drawLine(
        Offset((a.dx - 12) * unit, (a.dy - 12) * unit),
        Offset((b.dx - 12) * unit, (b.dy - 12) * unit),
        bladePaint,
      );
    }
    canvas.restore();

    final coreRadius = 2.2 * unit * lerpDouble(0.55, 1.0, progress)!;
    canvas.drawCircle(
      center,
      coreRadius,
      Paint()..color = coreColor.withValues(alpha: coreAlpha),
    );
  }

  @override
  bool shouldRepaint(_AperturePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.outerColor != outerColor ||
      oldDelegate.bladeColor != bladeColor ||
      oldDelegate.coreColor != coreColor ||
      oldDelegate.coreAlpha != coreAlpha;
}
