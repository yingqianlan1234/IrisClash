import 'package:flutter/widgets.dart';

import 'iris_node_frame.dart';

class NodeTransition extends StatelessWidget {
  const NodeTransition({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: NodeInk(context).paper,
    child: RepaintBoundary(child: child),
  );
}
