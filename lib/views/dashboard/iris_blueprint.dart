import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import 'iris_modules.dart';
import 'iris_add_tray.dart';
import 'iris_visibility_panel.dart';

class IrisTool extends StatelessWidget {
  const IrisTool({
    super.key,
    this.calibrate = false,
    required this.label,
    required this.glyph,
    required this.onTap,
  });
  final bool calibrate;
  final String label;
  final Glyph glyph;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Semantics(
      button: true,
      child: PressRegion(
        onTap: onTap,
        shape: AppShape.circle,
        hoverColor: context.colorScheme.irisSurfaceHover,
        child: SizedBox.square(
          dimension: calibrate ? 40 : 44,
          child: Center(
            child: NeonIcon(
              glyph,
              size: 18,
              color: context.colorScheme.irisInk2,
            ),
          ),
        ),
      ),
    ),
  );
}

class IrisEditBar extends StatelessWidget {
  const IrisEditBar({
    super.key,
    required this.message,
    required this.adding,
    required this.onCancel,
    required this.onReset,
    required this.onSave,
    required this.onAdd,
    required this.onImport,
  });
  final String message;
  final bool adding;

  final VoidCallback onCancel, onReset, onSave;
  final VoidCallback? onImport;
  final VoidCallback? onAdd;
  @override
  Widget build(BuildContext context) {
    final s = context.appLocalizations;
    return Column(
      children: [
        Row(
          children: [
            IrisTool(label: s.cancel, glyph: AppGlyphs.close, onTap: onCancel),
            IrisTool(label: s.reset, glyph: AppGlyphs.reset, onTap: onReset),
            if (onImport case final action?)
              IrisTool(
                label: s.irisImport,
                glyph: AppGlyphs.importFile,
                onTap: action,
              ),
            if (onAdd case final toggle?)
              DecoratedBox(
                decoration: ShapeDecoration(
                  shape: IrisRadius.thumbShape(),
                  color: adding ? context.colorScheme.irisSurfaceActive : null,
                ),
                child: IrisTool(
                  label: s.add,
                  glyph: AppGlyphs.add,
                  onTap: toggle,
                ),
              ),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: PressRegion(
                    onTap: onSave,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        shape: IrisRadius.thumbShape(),
                        color: context.colorScheme.irisInk1,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        child: Text(
                          s.done,
                          style: IrisTypography.sm(
                            context,
                            emphasized: true,
                            color: context.colorScheme.irisOnAccent,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        Semantics(
          liveRegion: true,
          child: Text(message, style: AppTextStyle.footnote.of(context)),
        ),
        const SizedBox(height: 6),
      ],
    );
  }
}

double _handleHeight(BuildContext context) =>
    48 *
    (MediaQuery.textScalerOf(context).scale(16) / 16).clamp(
      1.0,
      double.infinity,
    );

class IrisHandle extends StatelessWidget {
  const IrisHandle({
    super.key,
    required this.slot,
    required this.selected,
    required this.select,
    required this.inline,
    required this.level,
    required this.cycle,
    this.summary,
    required this.index,
    required this.length,
    required this.onMove,
    required this.onRemove,
    required this.onResize,
  });
  static const settle = Cubic(.22, .8, .23, 1);
  final IrisSlot slot;
  final bool selected, inline;
  final VoidCallback select;
  final String level;
  final VoidCallback cycle;
  final Widget? summary;
  final int index, length;
  final void Function(IrisModule, int) onMove;
  final VoidCallback onRemove;
  final ValueChanged<IrisTier> onResize;

  void menu(BuildContext context) {
    select();
    final s = context.appLocalizations;
    IrisBottomSheet.show<void>(
      context: context,
      title: slot.module.label(context),
      closeLabel: s.done,
      builder: (context) {
        Widget action(String name, VoidCallback run) => IrisListRow(
          title: Text(name),
          onTap: () {
            Navigator.of(context).pop();
            run();
          },
        );
        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (index > 0)
                action(s.irisUp, () => onMove(slot.module, index - 1)),
              if (index + 1 < length)
                action(s.irisDown, () => onMove(slot.module, index + 1)),
              for (final tier in IrisTier.values)
                action(
                  '${tier.height.toInt()} dp${tier == slot.tier ? " ✓" : ""}',
                  () => onResize(tier),
                ),
              action(s.remove, onRemove),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final module = slot.module;
    final full = inline || slot.tier == IrisTier.small;
    return DragTarget<IrisModule>(
      onWillAcceptWithDetails: (d) => d.data != module,
      onAcceptWithDetails: (d) => onMove(d.data, index),
      builder: (context, candidates, _) => CustomPaint(
        painter: _RowMark(scheme.onSurface, selected || candidates.isNotEmpty),
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            height: full ? double.infinity : _handleHeight(context),
            child: Row(
              children: [
                Expanded(
                  flex: inline ? 5 : 3,
                  child: _RowDrag(
                    slot: slot,
                    select: select,
                    child: Semantics(
                      selected: selected,
                      button: true,
                      label: module.label(context),
                      child: PressRegion(
                        onTap: () => menu(context),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 60,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        module.label(context),
                                        maxLines: 1,
                                        style: AppTextStyle.footnote.of(
                                          context,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    height: 22,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        children: [
                                          CustomPaint(
                                            size: const Size(18, 22),
                                            painter: _Grip(
                                              scheme.onSurfaceVariant,
                                            ),
                                          ),
                                          Text(
                                            '${slot.tier.height.toInt()}',
                                            style: AppTextStyle.caption2
                                                .of(context)
                                                .toTabular,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (summary != null)
                              Expanded(child: IgnorePointer(child: summary!)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: IrisLevel(
                      level: level,
                      onTap: () {
                        select();
                        cycle();
                      },
                    ),
                  ),
                ),
                IrisTool(
                  label: context.appLocalizations.remove,
                  glyph: AppGlyphs.remove,
                  onTap: onRemove,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RowDrag extends StatefulWidget {
  const _RowDrag({
    required this.slot,
    required this.select,
    required this.child,
  });
  final IrisSlot slot;
  final VoidCallback select;
  final Widget child;

  @override
  State<_RowDrag> createState() => _RowDragState();
}

class _RowDragState extends State<_RowDrag>
    with SingleTickerProviderStateMixin {
  late final _return = AnimationController(
    vsync: this,
    value: 1,
    duration: IrisMotion.leave,
  );
  Offset _delta = Offset.zero;

  @override
  void dispose() {
    _return.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.disableAnimations) _return.value = 1;
  }

  void _release(DraggableDetails details) {
    if (context.disableAnimations) return;
    final box = context.findRenderObject() as RenderBox;
    _delta = box.globalToLocal(details.offset);
    _return.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) => LongPressDraggable<IrisModule>(
    data: widget.slot.module,
    onDragStarted: widget.select,
    onDragEnd: _release,
    feedback: IrisBadge(module: widget.slot.module, tier: widget.slot.tier),
    child: AnimatedBuilder(
      animation: _return,
      builder: (_, child) => Transform.translate(
        offset: _delta * (1 - IrisHandle.settle.transform(_return.value)),
        child: child,
      ),
      child: widget.child,
    ),
  );
}

class _Grip extends CustomPainter {
  const _Grip(this.ink);
  final Color ink;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = ink;
    for (final x in [-3.5, 3.5]) {
      for (final y in [-7.0, 0.0, 7.0]) {
        canvas.drawCircle(size.center(Offset(x, y)), 1.5, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Grip old) => old.ink != ink;
}

class _RowMark extends CustomPainter {
  const _RowMark(this.ink, this.selected);
  final Color ink;
  final bool selected;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = ink.withValues(alpha: .17);
    canvas.drawLine(Offset.zero, Offset(size.width, 0), paint);
    if (!selected) return;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [ink.withValues(alpha: .085), ink.withValues(alpha: 0)],
        ).createShader(rect),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, size.height * .23, 2, size.height * .54),
      paint..color = ink,
    );
  }

  @override
  bool shouldRepaint(_RowMark old) =>
      old.ink != ink || old.selected != selected;
}

class IrisFrame extends StatefulWidget {
  const IrisFrame({
    super.key,
    required this.index,
    required this.muted,
    required this.editing,
    required this.onEdit,
    this.controls,
    required this.child,
  });
  final int index;
  final bool muted, editing;
  final VoidCallback onEdit;
  final Widget? controls;
  final Widget child;
  @override
  State<IrisFrame> createState() => _IrisFrameState();
}

class _IrisFrameState extends State<IrisFrame> {
  final _contentKey = GlobalKey();
  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final duration = context.motionDuration(IrisMotion.feedback);
    final glazed = widget.index != 0;
    final content = DecoratedBox(
      key: _contentKey,
      decoration: glazed
          ? ShapeDecoration(
              color: scheme.irisSurface,
              shape: IrisRadius.sheetShape(
                side: BorderSide(color: scheme.irisLineSurface, width: 1),
              ),
              shadows: IrisShadows.surface(scheme.brightness),
            )
          : ShapeDecoration(shape: IrisRadius.sheetShape()),
      child: ClipRSuperellipse(
        borderRadius: IrisRadius.sheetRadius,
        child: Padding(
          padding: EdgeInsets.only(
            top: widget.controls == null ? 0 : _handleHeight(context),
          ),
          child: widget.child,
        ),
      ),
    );
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        if (!widget.editing)
          LongPressGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
                () => LongPressGestureRecognizer(
                  duration: const Duration(milliseconds: 450),
                ),
                (r) => r.onLongPress = widget.onEdit,
              ),
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedScale(
            alignment: Alignment.bottomCenter,
            scale: widget.editing && widget.index == 0 ? .94 : 1,
            duration: duration,
            curve: IrisMotion.enter,
            child: IgnorePointer(
              ignoring: widget.editing && widget.index != 0,
              child: RepaintBoundary(
                child: widget.muted
                    ? ColorFiltered(
                        key: const ValueKey('iris-muted'),
                        colorFilter: const ColorFilter.matrix([
                          .213,
                          .715,
                          .072,
                          0,
                          0,
                          .213,
                          .715,
                          .072,
                          0,
                          0,
                          .213,
                          .715,
                          .072,
                          0,
                          0,
                          0,
                          0,
                          0,
                          1,
                          0,
                        ]),
                        child: content,
                      )
                    : content,
              ),
            ),
          ),
          if (widget.controls case final controls?)
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: duration,
              curve: IrisMotion.enter,
              builder: (_, opacity, child) =>
                  Opacity(opacity: opacity, child: child),
              child: controls,
            ),
        ],
      ),
    );
  }
}
