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
        duration: context.motionDuration(const Duration(milliseconds: 360)),
        curve: const Cubic(.22, .8, .23, 1),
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
      children: [
        Expanded(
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
        Expanded(
          flex: 2,
          child: ValueListenableBuilder(
            valueListenable: reading,
            builder: (_, point, _) => FittedBox(
              fit: BoxFit.scaleDown,
              child: DefaultTextStyle(
                style: style.toJetBrainsMono.toTabular,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  textDirection: TextDirection.ltr,
                  spacing: 8,
                  children: [
                    SizedBox(
                      width: 59,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text('${point.$1.toStringAsFixed(1)}°'),
                      ),
                    ),
                    const Text('/'),
                    SizedBox(
                      width: 59,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text('${point.$2.toStringAsFixed(1)}°'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const Spacer(),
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
                                (point.dx - _FogTrack.radius) /
                                math.max(
                                  1,
                                  box.maxWidth - 2 * _FogTrack.radius,
                                ),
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
                      style: style.toJetBrainsMono.toTabular,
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
            duration: context.motionDuration(const Duration(milliseconds: 310)),
            curve: const Cubic(.22, .8, .23, 1),
            alignment: Alignment(density - 2.0, 0),
            child: FractionallySizedBox(
              widthFactor: 1 / 3,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  shape: AppShape.sm,
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xff39605c), Color(0xff264945)],
                  ),
                  shadows: const [
                    BoxShadow(
                      color: Color(0x26183b36),
                      offset: Offset(0, 2),
                      blurRadius: 4,
                    ),
                  ],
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
                          child: Text(
                            '${densityOption.count}',
                            style: style.toJetBrainsMono.toTabular.copyWith(
                              color: density == i + 1
                                  ? const Color(0xffffffff)
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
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
  static const radius = 9.0;
  final double progress;
  final Color ink, paper;
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2 + 4;
    final width = math.max(0.0, size.width - 2 * radius);
    final thumb = Offset(radius + width * progress, y);
    final paint = Paint()..strokeWidth = 1;
    for (var i = 0; i <= 20; i++) {
      final x = radius + width * i / 20;
      final major = i % 5 == 0;
      paint.color = ink.withValues(alpha: major ? .55 : .32);
      canvas.drawLine(
        Offset(x, y - (major ? 16 : 11)),
        Offset(x, y - 6),
        paint,
      );
    }
    paint
      ..strokeWidth = 2
      ..color = ink.withValues(alpha: .28);
    canvas.drawLine(Offset(radius, y), Offset(radius + width, y), paint);
    canvas.drawLine(Offset(radius, y), thumb, paint..color = ink);
    canvas.drawCircle(thumb, radius + 2, paint..color = paper);
    canvas.drawCircle(thumb, radius, paint..color = const Color(0xff315852));
    canvas.drawCircle(thumb, 2, paint..color = const Color(0xffffffff));
  }

  @override
  bool shouldRepaint(_FogTrack old) =>
      old.progress != progress || old.ink != ink || old.paper != paper;
}
