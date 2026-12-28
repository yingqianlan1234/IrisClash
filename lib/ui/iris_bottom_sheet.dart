import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import 'icons/icons.dart';
import 'iris_theme.dart';
import 'iris_tokens.dart';

Future<T?> showIrisBottomSheet<T>({
  required BuildContext context,
  required String title,
  required WidgetBuilder builder,
  String? closeLabel,
}) => IrisBottomSheet.show<T>(
  context: context,
  title: title,
  builder: builder,
  closeLabel: closeLabel,
);

class IrisBottomSheet extends StatelessWidget {
  const IrisBottomSheet({
    super.key,
    required this.title,
    required this.child,
    this.closeLabel,
  });

  static Future<T?> show<T>({
    required BuildContext context,
    required String title,
    required WidgetBuilder builder,
    String? closeLabel,
  }) {
    return showSheet<T>(
      context: context,
      builder: (sheetContext) => IrisBottomSheet(
        title: title,
        closeLabel: closeLabel,
        child: builder(sheetContext),
      ),
    );
  }

  final String title;
  final Widget child;
  final String? closeLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: scheme.irisSheetModal,
        shape: IrisRadius.modalTopShape(
          side: BorderSide(color: scheme.irisLineSurface, width: 1),
        ),
        shadows: IrisShadows.modal(scheme.brightness),
      ),
      child: ClipRSuperellipse(
        borderRadius: IrisRadius.modalTopRadius,
        child: Padding(
          padding: EdgeInsets.only(bottom: 18 + safeBottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 6),
                child: Center(
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: scheme.irisLineDock,
                      shape: AppShape.full,
                    ),
                    child: const SizedBox(width: 36, height: 4),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 12, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(title, style: IrisTypography.lg(context)),
                    ),
                    PressRegion(
                      onTap: () => Navigator.of(context).maybePop(),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: closeLabel != null
                            ? Text(
                                closeLabel!,
                                style: IrisTypography.sm(
                                  context,
                                  emphasized: true,
                                  color: scheme.irisAccent,
                                ),
                              )
                            : GlyphIcon(
                                AppGlyphs.close,
                                size: 18,
                                color: scheme.irisInk2,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              ColoredBox(
                color: scheme.irisLineHairline,
                child: const SizedBox(height: 1, width: double.infinity),
              ),
              Flexible(child: child),
            ],
          ),
        ),
      ),
    );
  }
}
