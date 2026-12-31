import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fl_clash/ui/iris_optics.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';

import 'globe_calibration.dart';

export 'package:fl_clash/ui/iris_tokens.dart' show GlassDepth;

Color glassMuted(BuildContext context) =>
    context.colorScheme.brightness == Brightness.dark
    ? const Color(0xffbdbdbd)
    : context.colorScheme.irisInk2;

Color glassLatency(BuildContext context, int? delay) =>
    delay != null && delay > 0 && delay <= 160
    ? context.colorScheme.irisStatusOk
    : glassMuted(context);

TextStyle glassText(
  BuildContext context, [
  double size = 13,
  bool strong = false,
  Color? color,
]) =>
    AppTextStyle.custom(
      context,
      size: size,
      leading: size * 1.3,
      weight: strong ? FontWeight.w700 : FontWeight.w500,
    ).toTabular.copyWith(
      color:
          color ??
          (strong ? context.colorScheme.irisInk1 : glassMuted(context)),
    );

const glassCorner = 6.0;
const controlCorner = 5.0;
ShapeDecoration glassControl(BuildContext context) {
  final dark = context.colorScheme.brightness == Brightness.dark;
  return ShapeDecoration(
    shape: AppShape.all(controlCorner).copyWith(
      side: BorderSide(
        color: context.colorScheme.irisInk1.withValues(alpha: .14),
      ),
    ),

    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Colors.white.withValues(alpha: dark ? .15 : .57),
        Colors.white.withValues(alpha: dark ? .04 : .31),
      ],
    ),
    shadows: [
      BoxShadow(
        offset: const Offset(0, 1),
        blurRadius: 3,
        color: Colors.black.withValues(alpha: .05),
      ),
    ],
  );
}

class IrisGlass extends StatelessWidget {
  const IrisGlass(this.depth, {super.key, required this.child});
  final GlassDepth depth;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final low = GlobeScope.of(context)?.reduceGlass ?? false;
    final shape = AppShape.all(glassCorner);
    final alpha = dark ? depth.dark : depth.light;
    final face = CustomPaint(
      foregroundPainter: _Rim(dark, depth == GlassDepth.exit),
      child: ColoredBox(
        color: scheme.irisSurface.withValues(
          alpha: low ? alpha + (1 - alpha) * .76 : alpha,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: dark ? .085 : .38),
                Colors.white.withValues(alpha: dark ? .015 : .08),
                Colors.black.withValues(alpha: dark ? .055 : .02),
                Colors.white.withValues(alpha: dark ? .01 : .12),
              ],
              stops: const [0, .38, .72, 1],
            ),
          ),
          child: child,
        ),
      ),
    );
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: shape.copyWith(
          side: BorderSide(
            color: Colors.black.withValues(alpha: .05),
            strokeAlign: BorderSide.strokeAlignOutside,
          ),
        ),
        shadows: [
          BoxShadow(
            offset: Offset(0, depth.dy),
            blurRadius: depth.blur,
            spreadRadius: -12,
            color: Colors.black.withValues(alpha: dark ? .54 : .14),
          ),
          glassContactShadow,
        ],
      ),
      child: ClipRSuperellipse(
        borderRadius: AppRadius.all(glassCorner),
        child: IrisLens(shape: shape, depth: depth, child: face),
      ),
    );
  }
}

class _Rim extends CustomPainter {
  const _Rim(this.dark, this.front);
  final bool dark, front;
  @override
  void paint(Canvas canvas, Size size) {
    final path = AppShape.all(
      glassCorner,
    ).getOuterPath((Offset.zero & size).deflate(.5));
    final top = Colors.white.withValues(alpha: dark ? .35 : .96);
    final side = glassRim(dark);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = ui.Gradient.linear(
        Offset.zero,
        const Offset(0, 7),
        [top, top, side],
        [0, .14, 1],
      );
    canvas.drawPath(path, paint);
    if (front) {
      final span = size.width < 400 ? size.width : 108.0;
      paint.shader = ui.Gradient.linear(Offset.zero, Offset(span, 0), [
        Colors.white.withValues(alpha: dark ? .18 : .3),
        Colors.white.withValues(alpha: 0),
      ]);
      canvas.drawLine(const Offset(glassCorner, .5), Offset(span, .5), paint);
    }
  }

  @override
  bool shouldRepaint(_Rim old) => old.dark != dark || old.front != front;
}

class IrisBackdrop extends StatefulWidget {
  const IrisBackdrop({super.key, required this.child});
  final Widget child;
  @override
  State<IrisBackdrop> createState() => _IrisBackdropState();
}

class _IrisBackdropState extends State<IrisBackdrop>
    with WidgetsBindingObserver {
  final phase = ValueNotifier<double>(0);
  Timer? timer;
  bool animated = false;
  bool foreground = false;
  bool focused = true;
  double amplitude = 1;
  bool active = false;
  ui.Image? dotsTexture;
  ui.Image? texture;
  (Size, bool, bool)? stamp;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = GlobeScope.of(context);
    amplitude = scope?.layout.glassQuality.motion ?? 1;
    animated =
        !context.disableAnimations &&
        !(scope?.reduceGlass ?? false) &&
        (scope?.layout.backgroundMotion ?? true);
    active = isPageActiveOf(context);
    syncMotion(WidgetsBinding.instance.lifecycleState);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    setState(() => syncMotion(state));
  }

  @override
  void didChangeViewFocus(ui.ViewFocusEvent event) {
    if (event.viewId != View.of(context).viewId) return;
    focused = event.state == ui.ViewFocusState.focused;
    setState(() => syncMotion(WidgetsBinding.instance.lifecycleState));
  }

  void syncMotion(AppLifecycleState? state) {
    foreground = active && focused && state == AppLifecycleState.resumed;
    if (!animated || !foreground) {
      timer?.cancel();
      timer = null;
      return;
    }
    final step =
        BackdropMotion.interval.inMilliseconds /
        BackdropMotion.period.inMilliseconds;
    final start = phase.value;
    timer ??= Timer.periodic(BackdropMotion.interval, (timer) {
      phase.value = (start + timer.tick * step) % 1;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    phase.dispose();
    dotsTexture?.dispose();
    texture?.dispose();
    super.dispose();
  }

  void _folds(Canvas canvas, Rect rect, bool dark, Color base) {
    final w = rect.width, h = rect.height;
    final light = dark ? Colors.white : Colors.black;
    Color shade(double amount) => Color.lerp(base, light, amount)!;
    final ground = dark ? Color.lerp(base, Colors.black, .46)! : base;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(w * .35, 0),
          Offset(w * .64, h * .66),
          [base, shade(dark ? .19 : .05), ground, ground],
          [0, .22, .63, 1],
        ),
    );
    final sweep = Path()
      ..moveTo(-w * .1, h * .14)
      ..lineTo(w * .37, -h * .12)
      ..lineTo(w * .61, -h * .12)
      ..quadraticBezierTo(w * .57, h * .32, -w * .1, h * .57)
      ..close();
    canvas.drawPath(
      sweep,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, h * .12),
          Offset(w * .6, h * .16),
          dark
              ? [shade(.37), shade(.2), ground]
              : [Colors.white, shade(.06), shade(.105)],
          [0, .5, 1],
        ),
    );
    final tail = Path()
      ..moveTo(w * .18, h * 1.1)
      ..quadraticBezierTo(w * .47, h * .95, w * 1.1, h * .48)
      ..lineTo(w * 1.1, h * .87)
      ..lineTo(w * .48, h * 1.1)
      ..close();
    canvas.drawPath(
      tail,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(w * .73, h * .67),
          Offset(w * .85, h * 1.02),
          [ground, shade(dark ? .39 : .12), shade(dark ? .12 : .045), ground],
          [0, .38, .80, 1],
        ),
    );
    if (!dark) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = ui.Gradient.radial(Offset.zero, w * .74, [
            Colors.white.withValues(alpha: .55),
            Colors.white.withValues(alpha: 0),
          ]),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.colorScheme.brightness == Brightness.dark;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: foreground ? 1 : 0),
      duration: foreground && !context.disableAnimations
          ? const Duration(milliseconds: 160)
          : Duration.zero,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _background(dark),
          BackdropGroup(child: widget.child),
        ],
      ),
      builder: (_, value, child) =>
          IrisExposure(value: foreground ? value : 0, child: child!),
    );
  }

  Widget _background(bool dark) {
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        if (size.isEmpty) return const SizedBox.shrink();
        final base = dark ? const Color(0xff111111) : const Color(0xfff5f5f5);
        if (stamp != (size, dark, animated)) {
          stamp = (size, dark, animated);
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder);
          final rect = Offset.zero & size;
          ui.Image finish(ui.PictureRecorder source) {
            final picture = source.endRecording();
            final image = picture.toImageSync(
              size.width.ceil(),
              size.height.ceil(),
            );
            picture.dispose();
            return image;
          }

          canvas.drawColor(base, BlendMode.src);
          canvas.saveLayer(
            rect,
            Paint()
              ..imageFilter = ui.ImageFilter.blur(
                sigmaX: 16,
                sigmaY: 16,
                tileMode: TileMode.clamp,
              ),
          );
          _folds(canvas, rect, dark, base);
          canvas.restore();
          texture?.dispose();
          dotsTexture?.dispose();
          dotsTexture = null;
          final dotRecorder = animated ? ui.PictureRecorder() : recorder;
          if (animated) texture = finish(recorder);
          final dotCanvas = animated ? Canvas(dotRecorder) : canvas;
          final dots = Paint()
            ..color = (dark ? Colors.white : Colors.black).withValues(
              alpha: .038,
            );
          for (double y = 4; y < size.height; y += 8) {
            for (double x = 4; x < size.width; x += 8) {
              dotCanvas.drawCircle(Offset(x, y), .8, dots);
            }
          }
          if (animated) {
            dotsTexture = finish(dotRecorder);
          } else {
            texture = finish(recorder);
          }
        }
        if (!animated) return RawImage(image: texture, fit: BoxFit.fill);
        return RepaintBoundary(
          child: CustomPaint(
            painter: _MovingFolds(texture!, base, dark, phase, amplitude),
            child: RawImage(image: dotsTexture, fit: BoxFit.fill),
          ),
        );
      },
    );
  }
}

class _MovingFolds extends CustomPainter {
  _MovingFolds(this.image, this.base, this.dark, this.phase, this.amplitude)
    : super(repaint: phase);

  final double amplitude;
  final ui.Image image;
  final Color base;
  final bool dark;
  final ValueNotifier<double> phase;

  @override
  void paint(Canvas canvas, Size size) {
    final angle = phase.value * 2 * math.pi;
    final drift =
        amplitude *
        (dark ? BackdropMotion.darkDrift : BackdropMotion.lightDrift);
    final fade =
        amplitude * (dark ? BackdropMotion.darkFade : BackdropMotion.lightFade);
    final w = image.width.toDouble(), h = image.height.toDouble();
    final source = Rect.fromLTWH(
      w * drift * (1 + math.sin(angle)),
      h * drift * (1 + math.cos(angle)),
      w * (1 - 2 * drift),
      h * (1 - 2 * drift),
    );
    final target = Offset.zero & size;
    canvas.drawRect(target, Paint()..color = base);
    canvas.drawImageRect(
      image,
      source,
      target,
      Paint()
        ..filterQuality = FilterQuality.low
        ..color = Colors.white.withValues(
          alpha: 1 - fade * (1 - math.cos(angle)) / 2,
        ),
    );
  }

  @override
  bool shouldRepaint(_MovingFolds old) =>
      image != old.image || amplitude != old.amplitude;
}
