import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/config.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';

import 'globe_calibration.dart';
import 'iris_modules.dart';

class IrisLevel extends StatelessWidget {
  const IrisLevel({
    super.key,
    required this.level,
    required this.onTap,
    this.name,
  });
  final String level;
  final String? name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.appLocalizations;
    final label = switch (level) {
      'hidden' => s.irisHidden,
      'compact' => s.irisCompact,
      _ => s.irisFull,
    };
    final badge = Text(
      label,
      style: AppTextStyle.caption1.of(context, emphasized: true),
    );
    return PressRegion(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: name == null
            ? SizedBox(height: 44, child: Center(widthFactor: 1, child: badge))
            : Opacity(
                opacity: level == 'hidden' ? .65 : 1,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        name!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.footnote.of(context),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 64),
                      child: FittedBox(fit: BoxFit.scaleDown, child: badge),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class IrisVisibilityPanel extends StatefulWidget {
  const IrisVisibilityPanel({
    super.key,
    required this.layout,
    required this.slots,
    required this.change,
    required this.rowHeight,
  });
  final IrisGlobeLayout layout;
  final List<IrisSlot> slots;
  final ValueChanged<IrisGlobeLayout> change;
  final double rowHeight;

  @override
  State<IrisVisibilityPanel> createState() => _IrisVisibilityPanelState();
}

class _IrisVisibilityPanelState extends State<IrisVisibilityPanel> {
  late final _controller = sheetScrollController(context);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final layout = widget.layout;
    final slots = widget.slots;
    final change = widget.change;
    final rowHeight = widget.rowHeight;
    final s = context.appLocalizations;
    Widget item(String key, String name) => IrisLevel(
      name: name,
      level: layout.level(key),
      onTap: () => change(layout.cycle(key)),
    );
    return LayoutBuilder(
      builder: (_, box) {
        final pin = box.maxHeight >= rowHeight * 2;
        Widget entry(int index) {
          if (index == 0) return item('exit', s.outboundExit);
          if (index == 1) return item('mode', s.outboundMode);
          final module = slots[index - 2].module;
          return item(anchorOf(module), module.label(context));
        }

        return Column(
          children: [
            if (pin)
              SizedBox(
                height: rowHeight,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    Expanded(child: entry(0)),
                    Expanded(child: entry(1)),
                  ],
                ),
              ),
            Expanded(
              child: GridView.builder(
                padding: EdgeInsets.zero,
                controller: _controller,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisExtent: rowHeight,
                  crossAxisSpacing: 8,
                ),
                itemCount: slots.length + (pin ? 0 : 2),
                itemBuilder: (_, i) => entry(i + (pin ? 2 : 0)),
              ),
            ),
          ],
        );
      },
    );
  }
}
