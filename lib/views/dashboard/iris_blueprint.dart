import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'iris_glass.dart';
import 'iris_modules.dart';

class IrisTool extends StatelessWidget {
  const IrisTool({
    super.key,
    required this.label,
    this.glyph,
    this.text = false,
    this.width,
    required this.onTap,
  });
  final String label;
  final Glyph? glyph;
  final bool text;
  final double? width;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Semantics(
      button: true,
      child: PressRegion(
        onTap: onTap,
        child: Container(
          height: 44,
          width: width ?? (text ? null : 44),
          padding: const EdgeInsets.all(5),
          child: Container(
            alignment: width == null ? null : Alignment.center,
            padding: EdgeInsets.symmetric(horizontal: text ? 10 : 0),
            decoration: glassControl(context),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                textDirection: glyph == AppGlyphs.chevronDown
                    ? TextDirection.rtl
                    : null,
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 6,
                children: [
                  if (glyph case final icon?)
                    GlyphIcon(
                      icon,
                      size: 16,
                      color: context.colorScheme.irisInk1,
                    ),
                  if (text)
                    Text(
                      label,
                      style: glassText(
                        context,
                        13,
                        false,
                        context.colorScheme.irisInk1,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class IrisChoice<T> extends StatelessWidget {
  const IrisChoice({
    super.key,
    required this.choices,
    required this.value,
    required this.onSelect,
  });
  final Map<T, String> choices;
  final T value;
  final ValueChanged<T> onSelect;
  @override
  Widget build(BuildContext context) => PopupAnchor(
    targetBuilder: (open) => IrisTool(
      label: choices[value] ?? choices.values.first,
      glyph: AppGlyphs.chevronDown,
      text: true,
      width: 86,
      onTap: open,
    ),
    popupBuilder: (_) => PopupMenu(
      items: [
        for (final entry in choices.entries)
          PopupMenuItem(
            label: entry.value,
            checked: entry.key == value,
            onPressed: () => onSelect(entry.key),
          ),
      ],
    ),
  );
}

class IrisHandle extends StatelessWidget {
  const IrisHandle({
    super.key,
    required this.index,
    required this.name,
    required this.move,
  });
  final int index;
  final String name;
  final ValueChanged<int> move;
  @override
  Widget build(BuildContext context) {
    final s = context.appLocalizations;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => move(-1),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => move(1),
      },
      child: Semantics(
        label: name,
        onIncrease: () => move(-1),
        onDecrease: () => move(1),
        child: ReorderableDragStartListener(
          index: index,
          child: Focus(
            child: Builder(
              builder: (context) => SizedBox.square(
                dimension: 44,
                child: CustomPaint(
                  painter: _Grip(
                    Focus.of(context).hasFocus
                        ? context.colorScheme.irisInk1
                        : glassMuted(context),
                  ),
                  child: Semantics(hint: '↑ ${s.irisUp} ↓ ${s.irisDown}'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Grip extends CustomPainter {
  const _Grip(this.ink);
  final Color ink;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = ink;
    for (final x in [-2.5, 2.5]) {
      for (final y in [-5.0, 0.0, 5.0]) {
        canvas.drawCircle(size.center(Offset(x, y)), 1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Grip old) => ink != old.ink;
}

extension IrisCommand on IrisModule {
  Glyph get icon => switch (this) {
    IrisModule.status => AppGlyphs.speed,
    IrisModule.mode => AppGlyphs.swap,
    IrisModule.exit || IrisModule.groups => AppGlyphs.proxies,
    IrisModule.speed => AppGlyphs.signal,
    IrisModule.connections => AppGlyphs.connections,
    _ => AppGlyphs.dashboard,
  };
}
