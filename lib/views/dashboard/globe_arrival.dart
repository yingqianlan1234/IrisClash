import 'package:flutter/widgets.dart';

import 'globe_calibration.dart';

enum GlobeBeat {
  globe(0),
  status(110),
  control(185),
  mode(255),
  metric(315),
  ribbon(375);

  const GlobeBeat(this.delay);
  final int delay;
}

class GlobeArrival extends StatelessWidget {
  const GlobeArrival(this.beat, {super.key, required this.child});
  final GlobeBeat beat;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope = GlobeScope.of(context);
    final light = scope?.light ?? false;
    final globe = beat == GlobeBeat.globe;
    final delay = light ? (globe ? 0 : 110) : beat.delay;
    final duration = light ? 380 : 780;
    final end = light ? 380 : delay + (globe ? 580 : 405);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context) || scope?.change != null
          ? Duration.zero
          : Duration(milliseconds: duration),
      curve: Interval(
        delay / duration,
        end / duration,
        curve: Curves.easeOutCubic,
      ),
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: globe
            ? Transform.scale(scale: .94 + .06 * t, child: child)
            : Transform.translate(
                offset: Offset(
                  0,
                  (beat == GlobeBeat.status ? -8 : 10) * (1 - t),
                ),
                child: child,
              ),
      ),
      child: child,
    );
  }
}
