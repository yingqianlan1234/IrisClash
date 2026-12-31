import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/plugins/battery.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'globe_calibration.dart';
import 'iris_blueprint.dart';
import 'iris_calibration_panel.dart';
import 'iris_glass.dart';
import 'iris_modules.dart';
import 'iris_telemetry.dart';

bool globeLightMode(int cores, bool? powerSaver, {bool mobile = true}) =>
    cores <= (mobile ? 4 : 2) || powerSaver == true;

class IrisEnvironment extends ConsumerWidget {
  const IrisEnvironment({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(
      appSettingProvider.select((s) => s.irisGlobeLayout),
    );
    return StreamBuilder<bool>(
      stream: batteryOptimization?.powerSaver,
      builder: (context, snapshot) => GlobeScope(
        light: globeLightMode(
          Platform.numberOfProcessors,
          snapshot.data,
          mobile: Platform.isAndroid || Platform.isIOS,
        ),
        layout: layout,
        change: null,
        child: child,
      ),
    );
  }
}

class IrisGrid {
  IrisGrid(
    List<IrisSlot> slots,
    double width, {
    required this.wide,
    required double scale,
    required int groupCount,
    required bool tight,
  }) {
    final gap = tight ? 16.0 : 26.0;
    double lift(IrisSlot slot) =>
        (slot.tier.index - slot.module.initial.index) * 24;
    final pair =
        slots.length >= 2 &&
        slots[0].module == IrisModule.status &&
        slots[1].module == IrisModule.exit;
    final combined =
        pair && slots.length >= 3 && slots[2].module == IrisModule.mode;
    var y = 0.0;
    if (pair) {
      final status = Rect.fromLTWH(
        0,
        0,
        wide ? width * .62 : width - 21,
        ((wide ? 257 : 214) + lift(slots.first)) * scale,
      );
      final left = wide ? status.right - 108 : 25.0;
      final exit = Rect.fromLTWH(
        left,
        status.bottom - (wide ? 54 : 22),
        width - left,
        ((wide ? 166 : 130) + lift(slots[1])) * scale,
      );
      rects[IrisModule.status] = status;
      rects[IrisModule.exit] = exit;
      y = exit.bottom;
      if (combined) {
        final mode = Rect.fromLTWH(
          0,
          wide ? status.bottom + 40 : y + gap,
          wide ? width * .44 : width - 14,
          56 * scale,
        );
        rects[IrisModule.mode] = mode;
        y = math.max(y, mode.bottom);
      }
    }
    for (
      var i = combined
          ? 3
          : pair
          ? 2
          : 0;
      i < slots.length;
      i++
    ) {
      final slot = slots[i];
      final module = slot.module;
      if (y > 0) {
        y += tight
            ? 16
            : wide
            ? 64
            : 32;
      }
      if (i + 1 < slots.length &&
          {
            module,
            slots[i + 1].module,
          }.containsAll([IrisModule.quota, IrisModule.speed])) {
        final next = slots[++i];
        final x = wide ? width * .06 : 11.0;
        final w = wide ? width * .89 : width - x;
        final height = ((wide ? 132 : 204) + lift(slot) + lift(next)) * scale;
        telemetry = Rect.fromLTWH(x, y, w, height);
        final ratio = module == IrisModule.quota ? .45 : .55;
        rects[module] = Rect.fromLTWH(
          x,
          y,
          wide ? w * ratio : w,
          wide ? height : height / 2,
        );
        rects[next.module] = Rect.fromLTWH(
          wide ? x + w * ratio : x,
          wide ? y : y + height / 2,
          wide ? w * (1 - ratio) : w,
          wide ? height : height / 2,
        );
        y += height;
        continue;
      }
      final rows = wide
          ? (groupCount.clamp(0, 6) + 1) ~/ 2
          : groupCount.clamp(0, 4);
      final h = switch (module) {
        IrisModule.status => (wide ? 257 : 214) + lift(slot),
        IrisModule.exit => (wide ? 166 : 130) + lift(slot),
        IrisModule.mode => 56.0,
        IrisModule.speed || IrisModule.quota => 108 + lift(slot),
        IrisModule.groups =>
          (rows == 0 ? 104 : (wide ? 64 : 60) + rows * 45) + lift(slot),
        IrisModule.subscription => (wide ? 64 : 76) + lift(slot),
        IrisModule.traffic || IrisModule.connections => 108 + lift(slot),
        _ => slot.tier.height,
      };
      rects[module] = Rect.fromLTWH(0, y, width, h * scale);
      y += h * scale;
    }
    height = y;
  }
  final bool wide;
  late final double height;
  Rect? telemetry;
  final rects = <IrisModule, Rect>{};
}

class IrisBoard extends ConsumerStatefulWidget {
  const IrisBoard({
    super.key,
    required this.controller,
    required this.alert,
    required this.groupCount,
    required this.tile,
  });
  final ScrollController controller;
  final Widget? alert;
  final int groupCount;
  final Widget Function(IrisSlot slot) tile;
  @override
  ConsumerState<IrisBoard> createState() => _IrisBoardState();
}

class _IrisBoardState extends ConsumerState<IrisBoard> {
  final boundary = GlobalKey();

  bool editing = false;
  Future<void> edit(bool light) async {
    if (editing) return;
    final render =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;

    final snapshot = render.toImageSync(
      pixelRatio: MediaQuery.devicePixelRatioOf(context).clamp(1, 2),
    );
    final host = context
        .getInheritedWidgetOfExactType<CalibrationHost>()
        ?.onEditing;
    editing = true;
    host?.call(true);
    final duration = context.motionDuration(const Duration(milliseconds: 180));
    final route = PageRouteBuilder<void>(
      transitionDuration: duration,
      reverseTransitionDuration: duration,
      pageBuilder: (context, animation, _) => IrisCalibrationPanel(
        snapshot: snapshot,
        light: light,
        animation: animation,
      ),
    );
    try {
      await Navigator.of(context).push(route);
      await route.completed;
    } finally {
      snapshot.dispose();
      editing = false;
      host?.call(false);
    }
  }

  Widget panels(List<IrisSlot> slots, IrisGrid grid) {
    final joint = grid.telemetry;
    final parts = [
      for (final slot in slots)
        if (joint != null &&
            (slot.module == IrisModule.quota ||
                slot.module == IrisModule.speed))
          slot,
    ];
    return SizedBox(
      height: grid.height,
      child: Stack(
        children: [
          for (final slot in slots)
            if (!parts.contains(slot))
              Positioned.fromRect(
                key: ValueKey(slot.module.id),
                rect: grid.rects[slot.module]!,
                child: switch (slot.module) {
                  IrisModule.exit => BackdropGroup(
                    child: IrisGlass(GlassDepth.exit, child: widget.tile(slot)),
                  ),
                  IrisModule.status => IrisGlass(
                    GlassDepth.status,
                    child: widget.tile(slot),
                  ),
                  IrisModule.mode => IrisGlass(
                    GlassDepth.mode,
                    child: widget.tile(slot),
                  ),
                  _ => IrisGlass(
                    GlassDepth.telemetry,
                    child: widget.tile(slot),
                  ),
                },
              ),
          if (joint != null)
            Positioned.fromRect(
              rect: joint,
              child: IrisGlass(
                GlassDepth.telemetry,
                child: Stack(
                  children: [
                    for (final part in parts)
                      Positioned.fromRect(
                        rect: grid.rects[part.module]!.shift(-joint.topLeft),
                        child: widget.tile(part),
                      ),
                    if (grid.wide)
                      Positioned(
                        left: grid.rects[parts.first.module]!.width,
                        top: 0,
                        bottom: 0,
                        child: const Center(child: TelemetryDivider()),
                      )
                    else
                      Center(
                        child: Container(
                          height: 1,
                          margin: const EdgeInsets.symmetric(horizontal: 24),
                          color: context.colorScheme.irisInk1.withValues(
                            alpha: .14,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget header(bool light) {
    final s = context.appLocalizations;
    return Row(
      children: [
        Expanded(child: Text(s.overview, style: glassText(context, 21, true))),
        IrisTool(
          label: s.irisEditLayout,
          glyph: AppGlyphs.edit,
          text: true,
          onTap: () => edit(light),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(
      appSettingProvider.select((s) => s.irisOverviewModules),
    );
    if (GlobeScope.of(context) == null) {
      return IrisEnvironment(
        child: Builder(builder: (context) => _board(context, saved)),
      );
    }
    return _board(context, saved);
  }

  Widget _board(BuildContext context, List<String>? saved) {
    final scope = GlobeScope.of(context)!;
    final layout = scope.layout;
    final windowWidth = MediaQuery.sizeOf(context).width;
    final slots = overviewSlots(saved)
        .map(
          (slot) => slot.module.tiers(windowWidth).contains(slot.tier)
              ? slot
              : (module: slot.module, tier: slot.module.initial),
        )
        .where(
          (slot) =>
              slot.module == IrisModule.status ||
              layout.level(anchorOf(slot.module)) != 'hidden',
        )
        .toList();
    final bottom = context.bottomInset;
    final top = MediaQuery.paddingOf(context).top;
    final scale = math.max(
      1.0,
      MediaQuery.textScalerOf(context).scale(16) / 16,
    );
    final light = scope.light;
    return RepaintBoundary(
      key: boundary,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const IrisBackdrop(),
          LayoutBuilder(
            builder: (context, box) {
              final wide = box.maxWidth >= 840;
              final tight = box.maxHeight - top - bottom < 740;
              final width = math.min(
                wide ? 980.0 : 690.0,
                math.max(0.0, box.maxWidth - 32),
              );
              final grid = IrisGrid(
                slots,
                width,
                wide: wide,
                scale: scale,
                groupCount: widget.groupCount,
                tight: tight,
              );
              return GestureDetector(
                behavior: HitTestBehavior.translucent,
                onLongPress: () => edit(light),
                child: SingleChildScrollView(
                  controller: widget.controller,
                  padding: EdgeInsets.only(
                    top:
                        top +
                        (tight
                            ? 8
                            : wide
                            ? 44
                            : 20),
                    bottom: bottom + 32,
                  ),
                  child: Center(
                    child: SizedBox(
                      width: width,
                      child: BackdropGroup(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            header(light),
                            SizedBox(
                              height: tight
                                  ? 16
                                  : wide
                                  ? 60
                                  : 41,
                            ),
                            ?widget.alert,
                            panels(slots, grid),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
