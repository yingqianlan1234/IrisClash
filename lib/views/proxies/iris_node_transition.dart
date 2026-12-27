import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';

import '../iris_motion.dart';
import 'iris_node_frame.dart';

class NodeTransition extends StatefulWidget {
  const NodeTransition({super.key, required this.child});
  final Widget child;
  @override
  State<NodeTransition> createState() => _NodeTransitionState();
}

class _NodeTransitionState extends State<NodeTransition>
    with SingleTickerProviderStateMixin {
  late Widget _shown = widget.child;
  late final _opacity = AnimationController(
    vsync: this,
    value: 1,
    duration: IrisMotion.feedback ~/ 2,
  )..addStatusListener(_advance);
  bool _leaving = false;

  void _advance(AnimationStatus status) {
    if (status != AnimationStatus.dismissed || !_leaving) return;
    setState(() {
      _shown = widget.child;
      _leaving = false;
    });
    _opacity.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.disableAnimations) {
      _leaving = false;
      _shown = widget.child;
      _opacity.value = 1;
    }
  }

  @override
  void didUpdateWidget(NodeTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (context.disableAnimations || _opacity.isDismissed) {
      _shown = widget.child;
      _leaving = false;
      _opacity.value = 1;
    } else if (Widget.canUpdate(_shown, widget.child)) {
      _shown = widget.child;
      if (_leaving) {
        _leaving = false;
        _opacity.forward();
      }
    } else if (!_leaving) {
      _leaving = true;
      _opacity.reverse();
    }
  }

  @override
  void dispose() {
    _opacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: _leaving,
    child: ExcludeSemantics(
      excluding: _leaving,
      child: ExcludeFocus(
        excluding: _leaving,
        child: TickerMode(
          enabled: !_leaving,
          child: ColoredBox(
            color: NodeInk(context).paper,
            child: FadeTransition(
              opacity: _opacity.drive(CurveTween(curve: IrisMotion.enter)),
              child: RepaintBoundary(child: _shown),
            ),
          ),
        ),
      ),
    ),
  );
}
