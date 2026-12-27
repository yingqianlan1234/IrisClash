import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

class GlobeFrames extends ChangeNotifier {
  GlobeFrames(this.sources, {this.intervalMicros = interval}) {
    for (final source in sources) {
      source.addListener(_tick);
    }
  }
  static const interval = 1000000 ~/ 30;
  final List<Animation<double>> sources;
  final int intervalMicros;
  int? _next;
  void _tick() {
    final now = SchedulerBinding.instance.currentFrameTimeStamp.inMicroseconds;
    final next = _next;
    if (next != null && now < next && sources.any((a) => a.isAnimating)) return;
    _next = next == null || now - next >= intervalMicros
        ? now + intervalMicros
        : next + intervalMicros;
    notifyListeners();
  }

  @override
  void dispose() {
    for (final source in sources) {
      source.removeListener(_tick);
    }
    super.dispose();
  }
}
