import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/config.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';

import '../iris_motion.dart';
import 'globe_calibration.dart';
import 'globe_geometry.dart';
import 'iris_add_tray.dart';
import 'iris_modules.dart';
import 'iris_visibility_panel.dart';

enum IrisPanel { globe, visibility, add }

class IrisCalibrationPanel extends StatelessWidget {
  const IrisCalibrationPanel({
    super.key,
    required this.page,
    required this.select,
    required this.preview,
    required this.slots,
    required this.missing,
    required this.onAdd,
    required this.onLayout,
    required this.change,
    required this.rowHeight,
    required this.height,
  });
  final IrisPanel page;
  final ValueChanged<IrisPanel> select;
  final ValueNotifier<IrisGlobeLayout> preview;
  final List<IrisSlot> slots;
  final List<IrisModule> missing;
  final ValueChanged<IrisModule> onAdd;
  final VoidCallback onLayout;
  final ValueChanged<IrisGlobeLayout> change;
  final double rowHeight, height;

  @override
  Widget build(BuildContext context) {
    final s = context.appLocalizations;
    final scheme = context.colorScheme;
    Widget tab(String title, VoidCallback tap, [bool active = false]) =>
        Semantics(
          selected: active,
          button: true,
          child: PressRegion(
            onTap: tap,
            child: Container(
              height: 40,
              alignment: Alignment.center,
              decoration: ShapeDecoration(
                shape: AppShape.sm,
                color: active ? scheme.primaryContainer : null,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  style: AppTextStyle.footnote.of(context, emphasized: true),
                ),
              ),
            ),
          ),
        );
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: AppShape.sm,
        color: SurfaceLevel.card.colorOf(scheme),
        shadows: [
          BoxShadow(
            color: scheme.onSurface.withValues(alpha: .12),
            blurRadius: 16,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: AnimatedContainer(
        duration: context.motionDuration(IrisMotion.expand),
        curve: IrisMotion.enter,
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: tab(
                    s.irisGlobe,
                    () => select(IrisPanel.globe),
                    page == IrisPanel.globe,
                  ),
                ),
                Expanded(
                  child: tab(
                    s.irisVisibility,
                    () => select(IrisPanel.visibility),
                    page == IrisPanel.visibility,
                  ),
                ),
                const Spacer(),
                Expanded(child: tab(s.layout, onLayout)),
              ],
            ),
            Expanded(
              child: TweenAnimationBuilder<double>(
                key: ValueKey(page),
                tween: Tween(begin: 0, end: 1),
                duration: context.motionDuration(IrisMotion.feedback),
                builder: (_, v, child) => Opacity(opacity: v, child: child),
                child: switch (page) {
                  IrisPanel.add => IrisAddTray(missing: missing, onAdd: onAdd),
                  IrisPanel.visibility => IrisVisibilityPanel(
                    layout: preview.value,
                    slots: slots,
                    change: change,
                    rowHeight: rowHeight,
                  ),
                  IrisPanel.globe => ValueListenableBuilder(
                    valueListenable: preview,
                    builder: (_, layout, _) => _GlobeControls(
                      layout: layout,
                      change: (next) => preview.value = next,
                      rowHeight: rowHeight,
                    ),
                  ),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class IrisComposition extends StatelessWidget {
  const IrisComposition({
    super.key,
    required this.preview,
    required this.reading,
  });
  final ValueNotifier<IrisGlobeLayout> preview;
  final ValueNotifier<(double, double)> reading;
  @override
  Widget build(BuildContext context) {
    final s = context.appLocalizations;
    final style = AppTextStyle.footnote.of(context, emphasized: true);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: ValueListenableBuilder(
            valueListenable: preview,
            builder: (_, layout, _) => PressRegion(
              onTap: () => preview.value = layout.copyWith(
                preset: layout.limb ? 'centered' : 'limb',
              ),
              child: SizedBox(
                height: 44,
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    layout.limb ? s.irisHorizon : s.irisCentered,
                    style: style,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ),
        ),
        Flexible(
          flex: 2,
          child: ValueListenableBuilder(
            valueListenable: reading,
            builder: (_, point, _) => FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${point.$1.toStringAsFixed(1)}° / ${point.$2.toStringAsFixed(1)}°',
                style: style.toJetBrainsMono,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _GlobeControls extends StatefulWidget {
  const _GlobeControls({
    required this.layout,
    required this.change,
    required this.rowHeight,
  });
  final IrisGlobeLayout layout;
  final ValueChanged<IrisGlobeLayout> change;
  final double rowHeight;

  @override
  State<_GlobeControls> createState() => _GlobeControlsState();
}

class _GlobeControlsState extends State<_GlobeControls> {
  late final _controller = sheetScrollController(context);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final layout = widget.layout;
    final change = widget.change;
    final scheme = context.colorScheme;
    final s = context.appLocalizations;
    final style = AppTextStyle.footnote.of(context, emphasized: true);
    final density = layout.dotDensity.clamp(1, 3);
    final fog = layout.fogIntensity.clamp(.55, 1.35);
    void setFog(double v) =>
        change(layout.copyWith(fogIntensity: v.clamp(.55, 1.35)));
    Widget row(String label, Widget control) => SizedBox(
      height: widget.rowHeight,
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(label, style: style),
            ),
          ),
          Expanded(child: control),
        ],
      ),
    );
    return SingleChildScrollView(
      controller: _controller,
      child: Column(
        children: [
          row(s.irisDots, _density(context, density, style)),
          row(
            s.irisFog,
            Row(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (_, box) {
                      void update(Offset point) => setFog(
                        .55 +
                            .8 *
                                (point.dx - 10) /
                                math.max(1, box.maxWidth - 20),
                      );
                      return Semantics(
                        label: s.irisFog,
                        value: '${(fog * 100).round()}%',
                        increasedValue:
                            '${((fog + .01).clamp(.55, 1.35) * 100).round()}%',
                        decreasedValue:
                            '${((fog - .01).clamp(.55, 1.35) * 100).round()}%',
                        slider: true,
                        onIncrease: () => setFog(fog + .01),
                        onDecrease: () => setFog(fog - .01),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapUp: (d) => update(d.localPosition),
                          onHorizontalDragStart: (d) => update(d.localPosition),
                          onHorizontalDragUpdate: (d) =>
                              update(d.localPosition),
                          child: CustomPaint(
                            size: Size.infinite,
                            painter: _FogTrack(
                              (fog - .55) / .8,
                              scheme.onSurface,
                              SurfaceLevel.card.colorOf(scheme),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                SizedBox(
                  width: 58,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      '${(fog * 100).round()}%',
                      style: style.toJetBrainsMono,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _density(BuildContext context, int density, TextStyle style) {
    final scheme = context.colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.all(3),
      decoration: ShapeDecoration(
        shape: AppShape.sm,
        color: scheme.surfaceContainerHigh,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedAlign(
            duration: context.motionDuration(IrisMotion.feedback),
            curve: IrisMotion.enter,
            alignment: Alignment(density - 2.0, 0),
            child: FractionallySizedBox(
              widthFactor: 1 / 3,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  shape: AppShape.sm,
                  color: SurfaceLevel.card.colorOf(scheme),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final (i, densityOption) in GlobeDensity.values.indexed)
                Expanded(
                  child: Semantics(
                    selected: density == i + 1,
                    button: true,
                    child: PressRegion(
                      onTap: () => widget.change(
                        widget.layout.copyWith(dotDensity: i + 1),
                      ),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('${densityOption.count}', style: style),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FogTrack extends CustomPainter {
  const _FogTrack(this.progress, this.ink, this.paper);
  final double progress;
  final Color ink, paper;
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final width = math.max(0.0, size.width - 20);
    final paint = Paint()
      ..color = ink.withValues(alpha: .35)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(10, y), Offset(10 + width, y), paint);
    for (var i = 0; i <= 16; i++) {
      final x = 10 + width * i / 16;
      final h = i.isEven ? 4.0 : 2.0;
      canvas.drawLine(Offset(x, y - h), Offset(x, y + h), paint);
    }
    final thumb = Offset(10 + width * progress, y);
    canvas.drawCircle(thumb, 8, paint..color = paper);
    canvas.drawCircle(
      thumb,
      8,
      paint
        ..color = ink
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_FogTrack old) =>
      old.progress != progress || old.ink != ink || old.paper != paper;
}
