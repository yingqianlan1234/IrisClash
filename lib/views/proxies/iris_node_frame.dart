import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';

import '../iris_motion.dart';

class NodeInk {
  NodeInk(BuildContext context, [bool selected = false])
    : scheme = context.colorScheme,
      dark = context.colorScheme.brightness == Brightness.dark,
      inverted = selected;
  final ColorScheme scheme;
  final bool dark, inverted;
  Color get paper => scheme.irisCanvas;
  Color get surface => scheme.irisSurface;
  Color get well => scheme.irisWell;
  Color get block => scheme.irisAccent;
  Color get ink => inverted ? scheme.irisOnAccent : scheme.irisInk1;
  Color get muted =>
      inverted ? scheme.irisSelectedSecondaryFg : scheme.irisInk3;
  Color get line => scheme.irisLineHairline;
  Color get down => inverted ? scheme.irisSelectedErrorFg : scheme.irisDanger;
  Color latency(int? delay) {
    if (delay == null || delay == 0) return muted;
    if (delay < 0) return down;
    if (delay > 120) {
      return inverted ? scheme.irisSelectedWarningFg : scheme.irisWarn;
    }
    return inverted ? ink : scheme.irisAccent;
  }
}

class NodeFrame extends StatefulWidget {
  const NodeFrame({
    super.key,
    required this.active,
    required this.builder,
    this.pulse = 0,
  });
  final bool active;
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
    final end = widget.active ? 1.0 : 0.0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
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
        child: TweenAnimationBuilder<double>(
          duration: context.motionDuration(IrisMotion.mid),
          curve: IrisMotion.springCurve,
          tween: Tween(begin: end, end: end),
          builder: (context, t, _) {
            final colors = NodeInk(context, t >= .5);
            return Transform.scale(
              scale: 1 - .018 * (1 - (2 * t - 1).abs()),
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: Color.lerp(
                    colors.block.withValues(alpha: 0),
                    colors.block,
                    IrisMotion.springCurve.transform(t),
                  )!,
                  shape: IrisRadius.sheetShape(),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 64),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 32,
                        child: t == 0
                            ? null
                            : Transform.scale(
                                scale: Curves.easeOut.transform(t),
                                child: GlyphIcon(
                                  AppGlyphs.check,
                                  color: colors.ink,
                                  size: 16,
                                ),
                              ),
                      ),
                      Expanded(child: widget.builder(colors)),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class NodeDelay extends StatelessWidget {
  const NodeDelay({
    super.key,
    required this.colors,
    required this.delay,
    required this.busy,
    this.large = false,
    this.upstream = false,
  });
  final NodeInk colors;
  final int? delay;
  final bool busy, large, upstream;
  @override
  Widget build(BuildContext context) {
    final s = context.appLocalizations;
    final value = delay ?? 0;
    final down = !busy && value < 0;
    final color = busy ? colors.muted : colors.latency(value);
    final label = busy
        ? '···'
        : down
        ? (upstream ? s.nodePreTimeout : delayFailureText(value, s))
        : value == 0
        ? '—'
        : large
        ? '$value'
        : '$value ms';
    final style = AppTextStyle.custom(
      context,
      size: large ? (down ? 17 : 30) : (down ? 13 : 14),
      leading: large ? 36 : 19,
      weight: large ? FontWeight.w400 : FontWeight.w500,
    );
    return busy && !context.disableAnimations
        ? _Breath(style: style.copyWith(color: color))
        : Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              if (down && !large) StatusDot(color: color, hollow: true),
              Flexible(
                child: Text(
                  label,
                  style: (down ? style : style.toTabular).copyWith(
                    color: color,
                  ),
                ),
              ),
              if (large && value > 0 && !busy)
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
