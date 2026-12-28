import 'package:fl_clash/views/settings_location.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';

class IrisConfigCanvas extends StatelessWidget {
  const IrisConfigCanvas({
    super.key,
    required this.children,
    this.banner,
    this.controller,
    this.inset = true,
    this.extraCount = 0,
    this.extraBuilder,
  });

  final List<Widget> children;
  final Widget? banner;
  final ScrollController? controller;
  final bool inset;
  final int extraCount;
  final IndexedWidgetBuilder? extraBuilder;

  @override
  Widget build(BuildContext context) {
    final padding = inset ? context.listInsets.page() : EdgeInsets.zero;
    final items = [?banner, ...children];
    return IrisDotCanvas(
      child: IrisScrollShell(
        controller: controller,
        padding: padding,
        extraCount: extraCount,
        extraBuilder: extraBuilder,
        itemWrapper: (context, index, item) =>
            index == 0 && SettingsLocation.of(context) != null
            ? SettingsSeek(child: item)
            : item,
        children: items,
      ),
    );
  }
}
