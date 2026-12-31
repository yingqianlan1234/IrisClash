import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/iris_optics.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';

class NodeInk {
  NodeInk(BuildContext context, {this.inverse = false})
    : scheme = context.colorScheme;
  final bool inverse;
  final ColorScheme scheme;
  bool get dark => scheme.brightness == Brightness.dark;
  static const black = Color(0xff111110);
  static const white = Color(0xffffffff);
  Color get paper => dark ? scheme.irisCanvas : white;
  Color get corridor => dark ? scheme.irisWell : const Color(0xffecece6);
  Color get surface => inverse
      ? black
      : dark
      ? scheme.irisSurface
      : white;
  Color get well => dark ? scheme.irisWell : const Color(0xfff5f5f1);
  Color get ink => inverse
      ? white
      : dark
      ? scheme.irisInk1
      : black;
  Color get muted => inverse
      ? const Color(0xffb8b8b0)
      : dark
      ? scheme.irisInk2
      : const Color(0xff55554f);
  Color get line => dark ? const Color(0xff55554f) : const Color(0xffd4d4cc);
  Color latency(int? delay) {
    if (delay == null || delay <= 0) return muted;
    if (delay > 160) {
      return inverse
          ? white
          : dark
          ? ink
          : const Color(0xff4a4a44);
    }
    return inverse || dark ? const Color(0xff4ade80) : const Color(0xff15803d);
  }
}

TextStyle nodeStyle(
  BuildContext context,
  double size,
  Color color, [
  FontWeight weight = FontWeight.w800,
]) => AppTextStyle.custom(
  context,
  size: size,
  leading: size * 1.3,
  weight: weight,
).copyWith(color: color);

ShapeDecoration nodeBox(
  Color fill,
  Color edge, {
  double radius = 5,
  double width = 1.5,
}) => ShapeDecoration(
  color: fill,
  shape: AppShape.all(radius).copyWith(
    side: BorderSide(color: edge, width: width),
  ),
);

class NodePattern extends CustomPainter {
  const NodePattern(this.color, {this.step = 8, this.dash = false});
  final Color color;
  final double step;
  final bool dash;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    if (dash) {
      for (double x = 0; x < size.width; x += 8) {
        canvas.drawLine(
          Offset(x, 0),
          Offset((x + 5).clamp(0, size.width), 0),
          paint,
        );
      }
      return;
    }
    for (double y = step / 2; y < size.height; y += step) {
      for (double x = step / 2; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(NodePattern old) =>
      color != old.color || step != old.step || dash != old.dash;
}

class _Snap extends Curve {
  const _Snap();
  @override
  double transformInternal(double t) => t < .18
      ? t * .52 / .18
      : t < .52
      ? .52 + (t - .18) * .51 / .34
      : 1.03 - (t - .52) * .03 / .48;
}

class NodeSurface extends StatefulWidget {
  const NodeSurface({
    super.key,
    required this.active,
    required this.child,
    this.group = false,
    this.hero = false,
    this.relay = false,
  });
  final bool active, group, hero, relay;
  final Widget child;
  @override
  State<NodeSurface> createState() => _NodeSurfaceState();
}

class _NodeSurfaceState extends State<NodeSurface> {
  bool hover = false, pressed = false;
  void press(bool value) {
    if (pressed != value) setState(() => pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.active;
    final c = NodeInk(context, inverse: active);
    final lift = hover && !active;
    final relay = widget.relay;
    final radius = widget.group ? 6.0 : 8.0;
    final edge = lift
        ? c.ink
        : active
        ? (c.dark ? c.ink : NodeInk.black)
        : relay
        ? (c.dark ? c.muted : const Color(0xff3a3a36))
        : c.line;
    final duration = context.motionDuration(const Duration(milliseconds: 140));
    Widget content = widget.child;
    if (relay || widget.hero) {
      content = ClipRSuperellipse(
        borderRadius: AppRadius.all(radius),
        child: CustomPaint(
          painter: NodePattern(
            widget.hero
                ? const Color(0x16ffffff)
                : active
                ? const Color(0x1affffff)
                : c.ink.withValues(alpha: .11),
            step: relay ? 7 : 8,
          ),
          child: relay
              ? DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(left: BorderSide(width: 5, color: c.ink)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 5),
                    child: content,
                  ),
                )
              : content,
        ),
      );
    }
    return MouseRegion(
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) {
        press(false);
        setState(() => hover = false);
      },
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => press(true),
        onPointerUp: (_) => press(false),
        onPointerCancel: (_) => press(false),
        child: AnimatedScale(
          duration: duration,
          curve: const _Snap(),
          scale: pressed ? (widget.group ? .985 : .99) : 1,
          child: IrisLens(
            enabled: !active && !lift && !relay,
            shape: AppShape.all(radius),
            child: DecoratedBox(
              decoration: !active && !lift && !relay
                  ? IrisPageGlass.panel(
                      context,
                      AppShape.all(radius),
                      color: c.surface,
                    )
                  : ShapeDecoration(
                      shape: AppShape.all(radius).copyWith(
                        side: BorderSide(
                          width: widget.hero ? 1 : 1.5,
                          color: edge,
                        ),
                      ),
                      color: !active && (lift || relay) ? c.well : c.surface,
                      shadows: active || lift
                          ? [
                              BoxShadow(
                                color: NodeInk.black.withValues(
                                  alpha: active ? .45 : .14,
                                ),
                                offset: Offset(0, active ? 6 : 3),
                                blurRadius: active ? 16 : 8,
                                spreadRadius: active ? -6 : -3,
                              ),
                            ]
                          : null,
                    ),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

class NodeFrame extends StatefulWidget {
  const NodeFrame({
    super.key,
    required this.active,
    required this.builder,
    this.pulse = 0,
    this.relay = false,
  });
  final bool active, relay;
  final int pulse;
  final Widget Function(NodeInk) builder;
  @override
  State<NodeFrame> createState() => _NodeFrameState();
}

class _NodeFrameState extends State<NodeFrame>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: IrisMotion.scan,
  );
  @override
  void didUpdateWidget(NodeFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active || context.disableAnimations) {
      if (_pulse.isAnimating) _pulse.value = 0;
    } else if (oldWidget.active &&
        widget.pulse != oldWidget.pulse &&
        widget.pulse > 0) {
      _pulse.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = NodeInk(context, inverse: widget.active);
    final mobile = MediaQuery.sizeOf(context).width <= 600;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: widget.relay ? 5 : 4),
      child: ScaleTransition(
        scale: TweenSequence<double>([
          TweenSequenceItem(
            tween: Tween(
              begin: 1.0,
              end: 1.015,
            ).chain(CurveTween(curve: IrisMotion.enter)),
            weight: 35,
          ),
          TweenSequenceItem(
            tween: Tween(
              begin: 1.015,
              end: 1.0,
            ).chain(CurveTween(curve: IrisMotion.shift)),
            weight: 65,
          ),
        ]).animate(_pulse),
        child: NodeSurface(
          active: widget.active,
          relay: widget.relay,
          child: widget.relay
              ? widget.builder(colors)
              : Padding(
                  padding: EdgeInsets.symmetric(horizontal: mobile ? 13 : 16),
                  child: Row(
                    spacing: mobile ? 10 : 14,
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: nodeBox(
                          widget.active ? NodeInk.white : colors.well,
                          widget.active
                              ? NodeInk.white
                              : const Color(0xffb8b8b0),
                        ),
                        child: widget.active
                            ? const Center(
                                child: GlyphIcon(
                                  AppGlyphs.check,
                                  color: NodeInk.black,
                                  size: 16,
                                ),
                              )
                            : null,
                      ),
                      Expanded(child: widget.builder(colors)),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class NodeDelay extends StatefulWidget {
  const NodeDelay({
    super.key,
    required this.colors,
    required this.delay,
    required this.busy,
    this.large = false,
    this.compact = false,
    this.upstream = false,
  });
  final NodeInk colors;
  final int? delay;
  final bool busy, large, upstream, compact;

  @override
  State<NodeDelay> createState() => _NodeDelayState();
}

class _NodeDelayState extends State<NodeDelay> {
  late int _value = widget.delay ?? 0;

  @override
  void didUpdateWidget(NodeDelay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.busy || _value <= 0) {
      _value = widget.delay ?? 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.appLocalizations;
    final value = _value;
    final pending = widget.busy && value <= 0;
    final down = !pending && value < 0;
    final large = widget.large;
    final compact = widget.compact;
    final label = pending
        ? '···'
        : down
        ? (widget.upstream ? s.nodePreTimeout : delayFailureText(value, s))
        : value == 0
        ? '—'
        : '$value ms';
    final style = AppTextStyle.custom(
      context,
      size: large
          ? (down
                ? 17
                : MediaQuery.sizeOf(context).width <= 600
                ? 26
                : 30)
          : (down
                ? 13
                : compact
                ? 14
                : MediaQuery.sizeOf(context).width <= 600
                ? 15.5
                : 17),
      leading: large ? 36 : 19,
      weight: FontWeight.w800,
    );

    final disabled = context.disableAnimations;
    final Widget content;
    if (disabled) {
      content = _reading(
        context,
        style,
        value,
        value > 0 ? '$value' : label,
        down,
      );
    } else if (pending) {
      content = _Breath(style: style.copyWith(color: widget.colors.muted));
    } else if (value > 0) {
      content = TweenAnimationBuilder<int>(
        tween: IntTween(begin: value, end: value),
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        builder: (context, current, _) =>
            _reading(context, style, current, '$current', false),
      );
    } else {
      content = KeyedSubtree(
        key: ValueKey(label),
        child: _reading(context, style, value, label, down),
      );
    }
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: disabled
          ? content
          : AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: content,
            ),
    );
  }

  Widget _reading(
    BuildContext context,
    TextStyle style,
    int value,
    String label,
    bool down,
  ) {
    final colors = widget.colors;
    final large = widget.large;
    final color = widget.busy ? colors.muted : colors.latency(value);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        if (down && !large) StatusDot(color: color, hollow: true),
        Flexible(
          child: Text.rich(
            TextSpan(
              text: label,
              children: [
                if (!large && value > 0)
                  TextSpan(
                    text: ' ms',
                    style: nodeStyle(context, 12.5, color, FontWeight.w700),
                  ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: (down ? style : style.toTabular).copyWith(
              color: color,
              letterSpacing: large ? -1.2 : -.25,
            ),
          ),
        ),
        if (large && value > 0)
          Text(
            'ms',
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: colors.muted),
          ),
      ],
    );
  }
}

class StatusDot extends StatelessWidget {
  const StatusDot({super.key, required this.color, required this.hollow});
  final Color color;
  final bool hollow;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 7,
    child: DecoratedBox(
      decoration: ShapeDecoration(
        color: hollow ? null : color,
        shape: AppShape.circle.copyWith(
          side: BorderSide(color: color, width: 1.4),
        ),
      ),
    ),
  );
}

class _Breath extends StatefulWidget {
  const _Breath({required this.style});
  final TextStyle style;
  @override
  State<_Breath> createState() => _BreathState();
}

class _BreathState extends State<_Breath> with SingleTickerProviderStateMixin {
  late final _opacity = AnimationController(
    vsync: this,
    lowerBound: .58,
    upperBound: 1,
    duration: const Duration(milliseconds: 550),
  )..repeat(reverse: true);
  @override
  void dispose() {
    _opacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _opacity,
    child: Text(
      '···',
      semanticsLabel: context.appLocalizations.testingDelay,
      style: widget.style,
    ),
  );
}
