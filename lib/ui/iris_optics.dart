import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import 'iris_tokens.dart';

enum GlassQuality {
  smooth(.48, .42, .65),
  standard(.8, .75, 1),
  fine(1, 1, 1.24);

  const GlassQuality(this.blur, this.rim, this.motion);
  final double blur, rim, motion;
  static const key = 'glassQuality';
}

class IrisOpticsScope extends InheritedWidget {
  const IrisOpticsScope({
    super.key,
    required this.quality,
    required this.light,
    required this.reduceGlass,
    required super.child,
  });

  final GlassQuality quality;
  final bool light;
  final bool reduceGlass;

  @override
  bool updateShouldNotify(IrisOpticsScope oldWidget) =>
      quality != oldWidget.quality ||
      light != oldWidget.light ||
      reduceGlass != oldWidget.reduceGlass;
}

class IrisExposure extends InheritedWidget {
  const IrisExposure({super.key, required this.value, required super.child});
  final double value;

  @override
  bool updateShouldNotify(IrisExposure oldWidget) => value != oldWidget.value;
}

typedef IrisOptics = ({double sigma, double strength, double width, bool dark});

IrisOptics irisOptics(BuildContext context, GlassDepth depth) {
  final scope = context.dependOnInheritedWidgetOfExactType<IrisOpticsScope>();
  final quality = scope?.quality ?? GlassQuality.standard;
  final compact = MediaQuery.sizeOf(context).shortestSide <= 600;
  final exposure =
      context.dependOnInheritedWidgetOfExactType<IrisExposure>()?.value ?? 1.0;
  final low = scope?.reduceGlass ?? false;
  final radiusScale = (scope?.light ?? false)
      ? .5
      : compact
      ? .72
      : 1.0;
  return (
    sigma: low ? 0.0 : depth.sigma * quality.blur * radiusScale * exposure,
    strength: quality.rim * exposure * (low ? .6 : 1),
    width: compact ? 1.0 : 1.4,
    dark: context.colorScheme.brightness == Brightness.dark,
  );
}

ui.ImageFilter irisBlur(double sigma) =>
    ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.clamp);

class IrisLens extends StatelessWidget {
  const IrisLens({
    super.key,
    required this.shape,
    this.depth = GlassDepth.telemetry,
    this.enabled = true,
    required this.child,
  });
  final RoundedSuperellipseBorder shape;
  final GlassDepth depth;
  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled && !IrisPageGlass.of(context)) return child;
    final optics = enabled ? irisOptics(context, depth) : null;
    return CustomPaint(
      foregroundPainter: optics == null ? null : IrisBevel(shape, optics),
      child: Stack(
        fit: StackFit.passthrough,
        clipBehavior: Clip.none,
        children: [
          if (optics != null && optics.sigma > 0)
            Positioned.fill(
              child: ClipRSuperellipse(
                borderRadius: shape.borderRadius.resolve(
                  Directionality.of(context),
                ),
                child: BackdropFilter(
                  backdropGroupKey: depth == GlassDepth.telemetry
                      ? BackdropGroup.of(context)?.backdropKey
                      : null,
                  filter: irisBlur(optics.sigma),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}

class IrisBevel extends CustomPainter {
  const IrisBevel(this.shape, this.optics);
  final RoundedSuperellipseBorder shape;
  final IrisOptics optics;

  @override
  void paint(Canvas canvas, Size size) {
    final (:strength, :width, :dark, sigma: _) = optics;
    if (strength == 0 || size.shortestSide < 6) return;
    final highlight = const Color(
      0xffffffff,
    ).withValues(alpha: strength * (dark ? .33 : .94));
    final shadow = const Color(
      0xff000000,
    ).withValues(alpha: strength * (dark ? .38 : .16));
    final bounds = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    for (final inner in [false, true]) {
      paint.shader = ui.Gradient.linear(
        Offset.zero,
        bounds.bottomRight,
        inner
            ? [shadow, highlight, shadow, highlight]
            : [highlight, shadow, highlight, shadow],
        const [0, .38, .68, 1],
      );
      canvas.drawPath(
        shape.getOuterPath(bounds.deflate(width * (inner ? 1.5 : .5))),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(IrisBevel old) =>
      shape != old.shape || optics != old.optics;
}

class IrisPanelSliver extends DecoratedSliver {
  const IrisPanelSliver({
    super.key,
    required super.decoration,
    required super.sliver,
  });

  IrisOptics? _optics(BuildContext context) => IrisPageGlass.of(context)
      ? irisOptics(context, GlassDepth.telemetry)
      : null;

  @override
  RenderIrisPanel createRenderObject(BuildContext context) => RenderIrisPanel(
    decoration: decoration,
    configuration: createLocalImageConfiguration(context),
  )..optics = _optics(context);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderIrisPanel renderObject,
  ) {
    super.updateRenderObject(context, renderObject);
    renderObject.optics = _optics(context);
  }
}

class RenderIrisPanel extends RenderDecoratedSliver {
  RenderIrisPanel({required super.decoration, required super.configuration});

  IrisOptics? _optics;
  set optics(IrisOptics? value) {
    if (_optics == value) return;
    _optics = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => (_optics?.sigma ?? 0) > 0;

  @override
  void paint(PaintingContext context, Offset offset) {
    final optics = _optics;
    if (optics == null || !geometry!.visible) {
      super.paint(context, offset);
      return;
    }
    final rect = getMaxPaintRect();
    final shape =
        (decoration as ShapeDecoration).shape as RoundedSuperellipseBorder;
    if (optics.sigma > 0) {
      context.pushClipPath(true, offset, rect, shape.getOuterPath(rect), (
        context,
        offset,
      ) {
        context.addLayer(BackdropFilterLayer(filter: irisBlur(optics.sigma)));
      });
    }
    super.paint(context, offset);
    final canvas = context.canvas;
    canvas.save();
    canvas.translate(offset.dx + rect.left, offset.dy + rect.top);
    IrisBevel(shape, optics).paint(canvas, rect.size);
    canvas.restore();
  }
}
