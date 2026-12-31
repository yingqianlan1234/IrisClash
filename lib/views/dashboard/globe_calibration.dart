import 'package:fl_clash/models/config.dart';
import 'package:fl_clash/ui/iris_optics.dart';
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
  static const lightDrift = .038;
  static const darkFade = .14;
  static const lightFade = .17;
  static const key = 'backgroundMotion';
}

extension GlobeOptions on IrisGlobeLayout {
  GlassQuality get glassQuality => switch (anchors[GlassQuality.key]) {
    'smooth' => GlassQuality.smooth,
    'fine' => GlassQuality.fine,
    _ => GlassQuality.standard,
  };
  IrisGlobeLayout withQuality(GlassQuality quality) =>
      copyWith(anchors: {...anchors, GlassQuality.key: quality.name});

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
  GlobeScope({
    super.key,
    this.light = false,
    bool? reduceGlass,
    required this.layout,
    required this.change,
    this.reading,
    required Widget child,
  }) : reduceGlass = reduceGlass ?? light,
       super(
         child: IrisOpticsScope(
           quality: layout.glassQuality,
           light: light,
           reduceGlass: reduceGlass ?? light,
           child: child,
         ),
       );
  final bool light;
  final bool reduceGlass;
  final ValueNotifier<(double, double)>? reading;
  final IrisGlobeLayout layout;
  final ValueChanged<IrisGlobeLayout>? change;
  static GlobeScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlobeScope>();
  @override
  bool updateShouldNotify(GlobeScope oldWidget) =>
      light != oldWidget.light ||
      reduceGlass != oldWidget.reduceGlass ||
      layout != oldWidget.layout ||
      reading != oldWidget.reading ||
      (change == null) != (oldWidget.change == null);
}
