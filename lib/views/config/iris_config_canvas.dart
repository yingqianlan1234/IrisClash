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
      child: PrismListView(
        controller: controller,
        padding: padding.copyWith(
          top: context.contentTopPadding,
          bottom: 32 + context.bottomInset,
        ),
        itemCount: items.length + extraCount,
        itemBuilder: (context, index) {
          if (index >= items.length) {
            return extraBuilder!(context, index - items.length);
          }
          final item = items[index];
          return index == 0 && SettingsLocation.of(context) != null
              ? SettingsSeek(child: item)
              : item;
        },
      ),
    );
  }
}
