import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import 'iris_tokens.dart';

double irisScrollBottomClearance(BuildContext context) =>
    context.bottomInset + IrisSpace.dockBreathing;

class IrisScrollShell extends StatelessWidget {
  const IrisScrollShell({
    super.key,
    required this.children,
    this.controller,
    this.padding,
    this.topPadding,
    this.extraCount = 0,
    this.extraBuilder,
    this.itemWrapper,
  });

  final List<Widget> children;
  final ScrollController? controller;
  final EdgeInsets? padding;
  final double? topPadding;
  final int extraCount;
  final IndexedWidgetBuilder? extraBuilder;
  final Widget Function(BuildContext context, int index, Widget child)?
  itemWrapper;

  @override
  Widget build(BuildContext context) {
    final basePadding = padding ?? EdgeInsets.zero;
    final resolvedPadding = basePadding.copyWith(
      top: topPadding ?? context.contentTopPadding,
      bottom: irisScrollBottomClearance(context),
    );
    return ColoredBox(
      color: IrisPageGlass.of(context)
          ? Colors.transparent
          : SurfaceLevel.page.colorOf(context.colorScheme),
      child: PrismListView(
        controller: controller,
        padding: resolvedPadding,
        itemCount: children.length + extraCount,
        itemBuilder: (context, index) {
          if (index >= children.length) {
            return extraBuilder!(context, index - children.length);
          }
          final item = children[index];
          return itemWrapper?.call(context, index, item) ?? item;
        },
      ),
    );
  }
}
