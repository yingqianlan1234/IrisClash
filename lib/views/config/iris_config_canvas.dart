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
      child: LayoutBuilder(
        builder: (context, box) {
          final width = box.maxWidth;
          final margin = width >= 840
              ? ((width - 760) / 2).clamp(24.0, width)
              : width > 600
              ? ((width - 720) / 2).clamp(20.0, width)
              : inset
              ? 16.0
              : 0.0;
          return IrisScrollShell(
            controller: controller,
            padding: padding.copyWith(left: margin, right: margin),
            topPadding: context.isInCompactSheet
                ? null
                : context.appBarInset + 8,
            extraCount: extraCount,
            extraBuilder: extraBuilder,
            itemWrapper: (context, index, item) =>
                index == 0 && SettingsLocation.of(context) != null
                ? SettingsSeek(child: item)
                : item,
            children: items,
          );
        },
      ),
    );
  }
}
