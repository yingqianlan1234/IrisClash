import 'package:flutter/widgets.dart';

class GlobeFrames extends ChangeNotifier {
  GlobeFrames(this.sources) {
    for (final source in sources) {
      source.addListener(notifyListeners);
    }
  }

  final List<Animation<double>> sources;

  @override
  void dispose() {
    for (final source in sources) {
      source.removeListener(notifyListeners);
    }
    super.dispose();
  }
}

class GlobeScrollGate extends StatelessWidget {
  const GlobeScrollGate({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scroll = Scrollable.maybeOf(context, axis: Axis.vertical);
    if (scroll == null) return child;
    return ValueListenableBuilder<bool>(
      valueListenable: scroll.position.isScrollingNotifier,
      builder: (_, scrolling, child) =>
          TickerMode(enabled: !scrolling, child: child!),
      child: child,
    );
  }
}
