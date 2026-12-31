import 'package:fl_clash/ui/iris_motion.dart';
import 'package:flutter/widgets.dart';

class NodeTransition extends StatelessWidget {
  const NodeTransition({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      IrisPageArrival(destination: child.key, child: child);
}
