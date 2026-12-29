import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:fl_clash/common/app_update.dart';
import 'package:fl_clash/common/context.dart';
import 'package:fl_clash/common/l10n_labels.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/common.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/iris_motion.dart';
import 'package:fl_clash/ui/iris_theme.dart';
import 'package:fl_clash/ui/iris_tokens.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

class IrisBottomBar extends ConsumerStatefulWidget {
  const IrisBottomBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.floating,
  });

  final List<NavigationItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool floating;

  static double heightOf(BuildContext context) => math.max(
    IrisSpace.dockHeight,
    42.0 + MediaQuery.textScalerOf(context).scale(17.55),
  );

  static double marginOf(BuildContext context) =>
      IrisSpace.dockBottom + MediaQuery.paddingOf(context).bottom;

  static double insetOf(BuildContext context) =>
      heightOf(context) + marginOf(context);

  @override
  ConsumerState<IrisBottomBar> createState() => _IrisBottomBarState();
}

class _IrisBottomBarState extends ConsumerState<IrisBottomBar> {
  int? _drag;

  @override
  void didUpdateWidget(IrisBottomBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != widget.items.length) _drag = null;
  }

  void _track(double dx, double width) {
    if (width <= 0) return;
    final count = widget.items.length;
    final fraction = dx / width;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final index = ((rtl ? 1 - fraction : fraction) * count).floor().clamp(
      0,
      count - 1,
    );
    if (_drag != index) setState(() => _drag = index);
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.items.length;
    if (count == 0) return const SizedBox.shrink();
    final colors = context.colorScheme;
    final active = _drag ?? widget.selectedIndex;
    final sensitive = ref.watch(
      patchClashConfigProvider.select(
        (s) =>
            s.allowLan ||
            s.mitm.enable ||
            s.externalController != ExternalControllerStatus.close,
      ),
    );
    final update = ref.watch(
      appUpdateStateProvider.select((s) => s is UpdateReady),
    );
    final strings = context.appLocalizations;
    final alerts = [
      if (sensitive) strings.irisBoundary,
      if (update) strings.update,
    ].join(' · ');
    final shape = widget.floating
        ? IrisRadius.pillShape(
            side: BorderSide(color: colors.irisLineDock, width: 1),
          )
        : Border(top: BorderSide(color: colors.irisLineHairline, width: 1));
    final content = LayoutBuilder(
      builder: (_, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          excludeFromSemantics: true,
          onHorizontalDragStart: (e) => _track(e.localPosition.dx, width),
          onHorizontalDragUpdate: (e) => _track(e.localPosition.dx, width),
          onHorizontalDragCancel: () => setState(() => _drag = null),
          onHorizontalDragEnd: (e) {
            final target = _drag;
            setState(() => _drag = null);
            if (target != null) widget.onSelected(target);
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              IgnorePointer(
                child: RepaintBoundary(
                  child: AnimatedAlign(
                    alignment: AlignmentDirectional(
                      count == 1 ? 0 : 2 * active / (count - 1) - 1,
                      0,
                    ),
                    duration: context.motionDuration(IrisMotion.dock),
                    curve: IrisMotion.springCurve,
                    child: FractionallySizedBox(
                      widthFactor: 1 / count,
                      heightFactor: 1,
                      child: Padding(
                        padding: const EdgeInsets.all(5),
                        child: DecoratedBox(
                          key: const ValueKey('iris-navigation-ink'),
                          decoration: ShapeDecoration(
                            color: colors.irisSurfaceActive,
                            shape: AppShape.full,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, item) in widget.items.indexed)
                    Expanded(
                      child: _destination(
                        item,
                        index,
                        item.label == PageLabel.tools ? alerts : '',
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
    final shell = DecoratedBox(
      decoration: ShapeDecoration(
        color: widget.floating ? colors.irisDockBg : colors.irisSurface,
        shape: shape,
        shadows: widget.floating ? IrisShadows.dock(colors.brightness) : null,
      ),
      child: widget.floating
          ? ClipRSuperellipse(
              borderRadius: AppRadius.full,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: content,
              ),
            )
          : content,
    );
    return SizedBox(height: IrisBottomBar.heightOf(context), child: shell);
  }

  Widget _destination(NavigationItem item, int index, String alert) {
    final selected = index == widget.selectedIndex;
    final colors = context.colorScheme;
    final ink = selected ? colors.irisInk1 : colors.irisInk3;
    final label = item.label.label;
    void activate() => widget.onSelected(index);
    return Semantics(
      key: ValueKey('iris-nav-${item.label.name}'),
      container: true,
      selected: selected,
      button: true,
      label: label,
      hint: alert.isEmpty ? null : alert,
      onTap: activate,
      excludeSemantics: true,
      child: PressRegion(
        onTap: activate,
        overlay: PressRegion.pressOverlay,
        shape: AppShape.full,
        child: Tooltip(
          message: label,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 2,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    GlyphIcon(
                      item.glyph,
                      size: 19,
                      fill: selected ? 1 : 0,
                      color: selected ? colors.irisSignal : ink,
                    ),
                    if (alert.isNotEmpty)
                      PositionedDirectional(
                        top: -1,
                        end: -5,
                        child: DecoratedBox(
                          key: const ValueKey('iris-navigation-alert'),
                          decoration: ShapeDecoration(
                            color: colors.irisDanger,
                            shape: AppShape.full,
                          ),
                          child: const SizedBox.square(dimension: 6),
                        ),
                      ),
                  ],
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: IrisTypography.sm(
                    context,
                    emphasized: selected,
                    color: ink,
                  ).copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
