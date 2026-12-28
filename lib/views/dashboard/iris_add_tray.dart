import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';

import 'iris_modules.dart';

class IrisAddTray extends StatefulWidget {
  const IrisAddTray({super.key, required this.missing, required this.onAdd});
  final List<IrisModule> missing;
  final ValueChanged<IrisModule> onAdd;

  @override
  State<IrisAddTray> createState() => _IrisAddTrayState();
}

class _IrisAddTrayState extends State<IrisAddTray> {
  late final _controller = sheetScrollController(context);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      controller: _controller,
      scrollDirection: Axis.horizontal,
      children: [
        for (final m in widget.missing)
          LongPressDraggable<IrisModule>(
            delay: const Duration(milliseconds: 450),
            data: m,
            feedback: IrisBadge(module: m),
            child: PressRegion(
              onTap: () => widget.onAdd(m),
              child: IrisBadge(module: m, preview: true),
            ),
          ),
      ],
    );
  }
}

class IrisBadge extends StatelessWidget {
  const IrisBadge({
    super.key,
    required this.module,
    this.tier,
    this.preview = false,
  });
  final bool preview;
  final IrisTier? tier;
  final IrisModule module;
  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Container(
      margin: const EdgeInsets.all(4),
      padding: const EdgeInsets.all(10),
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        shape: IrisRadius.sheetShape(
          side: BorderSide(width: 1, color: scheme.irisLineSurface),
        ),
        color: scheme.irisSurface,
        shadows: preview ? null : IrisShadows.surface(scheme.brightness),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (preview)
            Flexible(
              child: FractionallySizedBox(
                heightFactor: 1,
                child: Center(
                  child: Container(
                    width: module.columns * 62,
                    height: module.initial.height * .55,
                    decoration: ShapeDecoration(
                      color: scheme.irisWell,
                      shape: IrisRadius.thumbShape(
                        side: BorderSide(color: scheme.irisLineHairline),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(switch (module.initial) {
                      IrisTier.small => 'S',
                      IrisTier.medium => 'M',
                      IrisTier.large => 'L',
                    }, style: AppTextStyle.caption1.of(context)),
                  ),
                ),
              ),
            ),
          Flexible(
            flex: 2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${(tier ?? module.initial).height.toInt()} dp\n${module.label(context)}',
                style: AppTextStyle.footnote.of(context, emphasized: true),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
