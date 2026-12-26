import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/config.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'iris_modules.dart';

String anchorOf(IrisModule module) => switch (module) {
  IrisModule.connections => 'conns',
  IrisModule.subscription => 'sub',
  _ => module.name,
};

extension GlobeOptions on IrisGlobeLayout {
  bool get limb => preset == 'limb';
  String level(String key) => anchors[key] ?? 'full';
  IrisGlobeLayout cycle(String key) => copyWith(
    anchors: {
      ...anchors,
      key: switch (level(key)) {
        'full' => 'compact',
        'compact' => 'hidden',
        _ => 'full',
      },
    },
  );
}

class CalibrationHost extends InheritedWidget {
  const CalibrationHost({
    super.key,
    required this.onEditing,
    required super.child,
  });
  final ValueChanged<bool> onEditing;
  @override
  bool updateShouldNotify(CalibrationHost oldWidget) =>
      oldWidget.onEditing != onEditing;
}

class GlobeScope extends InheritedWidget {
  const GlobeScope({
    super.key,
    this.light = false,
    required this.layout,
    required this.change,
    required super.child,
  });
  final bool light;
  final IrisGlobeLayout layout;
  final ValueChanged<IrisGlobeLayout>? change;
  static GlobeScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlobeScope>();
  @override
  bool updateShouldNotify(GlobeScope oldWidget) =>
      light != oldWidget.light ||
      layout != oldWidget.layout ||
      (change == null) != (oldWidget.change == null);
}

class CalibrationBar extends StatelessWidget {
  const CalibrationBar({
    required this.onLayout,
    super.key,
    required this.layout,
    required this.slots,
    required this.change,
  });
  final IrisGlobeLayout layout;
  final VoidCallback onLayout;
  final List<IrisSlot> slots;
  final ValueChanged<IrisGlobeLayout> change;
  @override
  Widget build(BuildContext context) {
    final s = context.appLocalizations;
    final density = layout.dotDensity.clamp(1, 3);
    final fog = layout.fogIntensity.clamp(.55, 1.35);
    Widget action(String text, VoidCallback tap) => PressRegion(
      onTap: tap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Text(
          text,
          style: AppTextStyle.footnote.of(context, emphasized: true),
        ),
      ),
    );
    final labels = {
      'exit': s.outboundExit,
      'mode': s.outboundMode,
      for (final slot in slots)
        anchorOf(slot.module): slot.module.label(context),
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            action(
              layout.limb ? s.irisHorizon : s.irisCentered,
              () => change(
                layout.copyWith(
                  preset: layout.limb ? 'centered' : 'limb',
                  centerLon: layout.limb ? 108 : 138,
                  centerLat: layout.limb ? 16 : 18,
                ),
              ),
            ),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${layout.centerLon.toStringAsFixed(1)}°  /  ${layout.centerLat.toStringAsFixed(1)}°',
                ),
              ),
            ),
            action(s.layout, onLayout),
          ],
        ),
        Row(
          children: [
            Text(s.irisDots),
            Expanded(
              child: Slider(
                value: density.toDouble(),
                min: 1,
                max: 3,
                divisions: 2,
                label: '${[3200, 5400, 7800][density - 1]}',
                onChanged: (v) =>
                    change(layout.copyWith(dotDensity: v.round())),
              ),
            ),
            Text(s.irisFog),
            Expanded(
              child: Slider(
                value: fog,
                min: .55,
                max: 1.35,
                label: '${(fog * 100).round()}%',
                onChanged: (v) => change(layout.copyWith(fogIntensity: v)),
              ),
            ),
          ],
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final e in labels.entries)
                Opacity(
                  opacity: layout.level(e.key) == 'hidden' ? .65 : 1,
                  child: action(
                    '${e.value} · ${switch (layout.level(e.key)) {
                      'compact' => s.irisCompact,
                      'hidden' => s.irisHidden,
                      _ => s.irisFull,
                    }}',
                    () => change(layout.cycle(e.key)),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
