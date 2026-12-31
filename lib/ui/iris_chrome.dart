import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import 'iris_motion.dart';
import 'iris_tokens.dart';

class IrisDotCanvas extends StatelessWidget {
  const IrisDotCanvas({super.key, required this.child, this.spacing = 18.0});

  final Widget child;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    if (IrisPageGlass.of(context)) return child;
    final scheme = context.colorScheme;
    return ColoredBox(color: SurfaceLevel.page.colorOf(scheme), child: child);
  }
}

class IrisRollingDigits extends StatelessWidget {
  const IrisRollingDigits(
    this.value, {
    super.key,
    this.style,
    this.unitStyle,
    this.duration = IrisMotion.feedback,
    this.curve = IrisMotion.enter,
  });

  final String value;
  final TextStyle? style;
  final TextStyle? unitStyle;
  final Duration duration;
  final Curve curve;

  @override
  Widget build(BuildContext context) {
    final parts = value.split(' ');
    final digits = parts.first.split('');
    final digitStyle =
        (style ?? AppTextStyle.title2.of(context, emphasized: true)).toTabular;
    final suffixStyle =
        (unitStyle ??
                AppTextStyle.caption1
                    .of(context)
                    .copyWith(color: context.colorScheme.onSurfaceVariant))
            .toTabular;
    final motionDuration = context.motionDuration(duration);
    return Semantics(
      label: value,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          for (final (i, digit) in digits.indexed)
            _RollingSlot(
              key: ValueKey('slot-${digits.length - i}'),
              digit: digit,
              style: digitStyle,
              duration: motionDuration,
              curve: curve,
            ),
          if (parts.length > 1)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(parts.sublist(1).join(' '), style: suffixStyle),
            ),
        ],
      ),
    );
  }
}

class _RollingSlot extends StatelessWidget {
  const _RollingSlot({
    super.key,
    required this.digit,
    required this.style,
    required this.duration,
    required this.curve,
  });

  final String digit;
  final TextStyle style;
  final Duration duration;
  final Curve curve;

  @override
  Widget build(BuildContext context) {
    final currentKey = ValueKey(digit);
    final child = Text(digit, key: currentKey, style: style);
    if (duration == Duration.zero) {
      return ClipRect(child: child);
    }
    return ClipRect(
      child: IrisSwitcher(
        duration: duration,
        reverseDuration: duration,
        switchInCurve: curve,
        transitionBuilder: (child, animation) {
          final isIncoming = child.key == currentKey;
          final offset = Tween<Offset>(
            begin: isIncoming ? const Offset(0, 0.85) : const Offset(0, -0.85),
            end: Offset.zero,
          ).animate(animation);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(position: offset, child: child),
          );
        },
        child: child,
      ),
    );
  }
}
