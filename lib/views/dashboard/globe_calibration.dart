import 'package:fl_clash/models/config.dart';
import 'package:flutter/widgets.dart';
import 'iris_modules.dart';

String anchorOf(IrisModule module) => switch (module) {
  IrisModule.connections => 'conns',
  IrisModule.subscription => 'sub',
  _ => module.name,
};

abstract final class BackdropMotion {
  static const period = Duration(seconds: 60);
  static const interval = Duration(milliseconds: 100);
  static const darkDrift = .026;
  static const lightDrift = .02;
  static const darkFade = .14;
  static const lightFade = .10;
  static const key = 'backgroundMotion';
}

extension GlobeOptions on IrisGlobeLayout {
  bool get backgroundMotion => anchors[BackdropMotion.key] != 'off';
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
    this.reading,
    required super.child,
  });
  final bool light;
  final ValueNotifier<(double, double)>? reading;
  final IrisGlobeLayout layout;
  final ValueChanged<IrisGlobeLayout>? change;
  static GlobeScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlobeScope>();
  @override
  bool updateShouldNotify(GlobeScope oldWidget) =>
      light != oldWidget.light ||
      layout != oldWidget.layout ||
      reading != oldWidget.reading ||
      (change == null) != (oldWidget.change == null);
}
