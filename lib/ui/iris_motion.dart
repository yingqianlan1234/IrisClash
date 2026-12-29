import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/context.dart';

abstract final class IrisMotion {
  static double phaseOpacity(double distance) =>
      (1 - 2 * distance.abs()).clamp(0.0, 1.0);

  static const springCurve = Cubic(0.22, 1, 0.36, 1);
  static const fast = Duration(milliseconds: 150);
  static const mid = Duration(milliseconds: 240);
  static const dock = Duration(milliseconds: 280);
  static const slow = Duration(milliseconds: 320);

  static const enter = Cubic(0.22, 1, 0.36, 1);
  static const reveal = Cubic(0.22, 1, 0.36, 1);
  static const trace = Cubic(0.22, 1, 0.36, 1);
  static const exit = Cubic(0.4, 0, 0.8, 0.4);
  static const shift = Cubic(0.22, 1, 0.36, 1);
  static const expand = Duration(milliseconds: 320);
  static const leave = Duration(milliseconds: 240);
  static const feedback = Duration(milliseconds: 150);
  static const peer = Duration(milliseconds: 260);
  static const scan = Duration(milliseconds: 640);
  static const arrival = Duration(milliseconds: 320);

  static const spring = _IrisSpring();
  static const power = Duration(milliseconds: 320);
  static const icon = Duration(milliseconds: 280);
  static const press = Duration(milliseconds: 150);
  static const lift = 6.0;
  static Duration arc(double length) =>
      Duration(milliseconds: (200 + length * .5).clamp(200, 400).round());
  static Curve row(int index) => Interval(
    index.clamp(0, 4) * 20 / arrival.inMilliseconds,
    1,
    curve: enter,
  );
}

class IrisSwitcher extends StatelessWidget {
  const IrisSwitcher({
    super.key,
    this.duration = IrisMotion.peer,
    this.reverseDuration = IrisMotion.leave,
    this.switchInCurve = IrisMotion.shift,
    this.transitionBuilder = AnimatedSwitcher.defaultTransitionBuilder,
    this.fill = false,
    required this.child,
  });
  final Duration duration, reverseDuration;
  final Curve switchInCurve;
  final AnimatedSwitcherTransitionBuilder transitionBuilder;
  final Widget child;
  final bool fill;

  @override
  Widget build(BuildContext context) {
    if (context.disableAnimations) return child;
    return AnimatedSwitcher(
      duration: duration,
      reverseDuration: reverseDuration,
      switchInCurve: switchInCurve,
      switchOutCurve: IrisMotion.exit.flipped,
      transitionBuilder: transitionBuilder,
      layoutBuilder: (current, previous) {
        Widget layer(Widget body, bool leaving) => Semantics(
          key: body.key,
          container: true,
          excludeSemantics: leaving,
          child: IgnorePointer(
            ignoring: leaving,
            child: ExcludeFocus(excluding: leaving, child: body),
          ),
        );
        return Stack(
          alignment: Alignment.center,
          fit: fill ? StackFit.expand : StackFit.loose,
          children: [
            if (previous.isNotEmpty) layer(previous.last, true),
            if (current != null) layer(current, false),
          ],
        );
      },
      child: child,
    );
  }
}

class IrisRail extends StatelessWidget {
  const IrisRail({
    super.key,
    required this.index,
    required this.count,
    required this.child,
  });
  final int index;
  final int count;
  final Widget child;
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      child,
      if (count > 0)
        PositionedDirectional(
          top: 0,
          start: 0,
          end: 0,
          child: IgnorePointer(
            child: AnimatedAlign(
              alignment: AlignmentDirectional(
                count < 2 ? 0 : 2 * index / (count - 1) - 1,
                0,
              ),
              duration: context.motionDuration(IrisMotion.peer),
              curve: IrisMotion.shift,
              child: FractionallySizedBox(
                widthFactor: 1 / count,
                child: Center(
                  child: SizedBox(
                    width: 32,
                    height: 2,
                    child: ColoredBox(color: context.colorScheme.onSurface),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

class _IrisSpring extends Curve {
  const _IrisSpring();
  @override
  double transformInternal(double t) {
    const points = [
      (0.0, 0.0),
      (.07, .09),
      (.16, .34),
      (.30, .71),
      (.44, .93),
      (.55, 1.0),
      (.66, 1.018),
      (.8, 1.009),
      (1.0, 1.0),
    ];
    for (var i = 1; i < points.length; i++) {
      final (end, to) = points[i];
      if (t <= end) {
        final (start, from) = points[i - 1];
        return lerpDouble(from, to, (t - start) / (end - start))!;
      }
    }
    return 1;
  }
}

class IrisDisclosure extends StatefulWidget {
  const IrisDisclosure({super.key, required this.open, required this.child});
  final bool open;
  final Widget child;
  @override
  State<IrisDisclosure> createState() => _IrisDisclosureState();
}

class _IrisDisclosureState extends State<IrisDisclosure>
    with SingleTickerProviderStateMixin {
  late final _progress = AnimationController(
    vsync: this,
    value: widget.open ? 1 : 0,
  );
  @override
  void didUpdateWidget(IrisDisclosure oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.open != oldWidget.open) {
      _progress.animateTo(
        widget.open ? 1 : 0,
        duration: context.motionDuration(
          Duration(milliseconds: widget.open ? 240 : 180),
        ),
        curve: IrisMotion.reveal,
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.disableAnimations) _progress.value = widget.open ? 1 : 0;
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _progress,
    builder: (context, _) {
      final t = _progress.value;
      if (t == 0 && !widget.open) return const SizedBox.shrink();
      return ClipRect(
        child: Align(
          heightFactor: t,
          alignment: Alignment.topCenter,
          child: IgnorePointer(
            ignoring: !widget.open,
            child: ExcludeFocus(
              excluding: !widget.open,
              child: ExcludeSemantics(
                excluding: !widget.open,
                child: widget.child,
              ),
            ),
          ),
        ),
      );
    },
  );
}

class IrisPageArrival extends StatefulWidget {
  const IrisPageArrival({
    super.key,
    required this.destination,
    this.distance = IrisMotion.lift,
    required this.child,
  });

  final Object? destination;
  final double distance;
  final Widget child;

  @override
  State<IrisPageArrival> createState() => _IrisPageArrivalState();
}

class _IrisPageArrivalState extends State<IrisPageArrival>
    with SingleTickerProviderStateMixin {
  late final _progress = AnimationController(vsync: this, value: 1);

  @override
  void didUpdateWidget(IrisPageArrival oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.destination == oldWidget.destination) return;
    if (context.disableAnimations) {
      _progress.value = 1;
      return;
    }
    _progress.duration = context.motionDuration(IrisMotion.peer);
    _progress.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.disableAnimations) _progress.value = 1;
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRect(
    child: AnimatedBuilder(
      animation: _progress,
      builder: (context, child) => Transform.translate(
        offset: Offset(
          0,
          widget.distance * (1 - IrisMotion.enter.transform(_progress.value)),
        ),
        child: child,
      ),
      child: RepaintBoundary(child: widget.child),
    ),
  );
}

class IrisSectionArrival extends StatefulWidget {
  const IrisSectionArrival({
    super.key,
    required this.destination,
    required this.child,
  });
  final Object? destination;
  final Widget child;
  @override
  State<IrisSectionArrival> createState() => _IrisSectionArrivalState();
}

class _IrisSectionArrivalState extends State<IrisSectionArrival>
    with SingleTickerProviderStateMixin {
  late final progress = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 180),
  );
  late final eased = progress.drive(CurveTween(curve: IrisMotion.enter));
  @override
  void didUpdateWidget(IrisSectionArrival oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.destination != widget.destination &&
        !context.disableAnimations) {
      progress.forward(from: 0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.disableAnimations) progress.value = 1;
  }

  @override
  void dispose() {
    progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRect(
    child: FadeTransition(
      opacity: eased,
      child: AnimatedBuilder(
        animation: eased,
        builder: (_, child) => Transform.translate(
          offset: Offset(0, 6 * (1 - eased.value)),
          child: child,
        ),
        child: RepaintBoundary(child: widget.child),
      ),
    ),
  );
}
