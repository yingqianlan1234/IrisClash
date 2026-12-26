import 'dart:math' as math;
import 'dart:io' show Platform;
import 'package:fl_clash/plugins/battery.dart';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../iris_motion.dart';
import 'iris_modules.dart';
import 'globe_calibration.dart';
import 'globe_arrival.dart';
import 'package:fl_clash/models/config.dart';
import 'iris_blueprint.dart';

class _ReorderCurve extends Curve {
  const _ReorderCurve();
  static final _spring = SpringSimulation(
    const SpringDescription(mass: 1, stiffness: 220, damping: 26),
    0,
    1,
    0,
  );
  @override
  double transformInternal(double t) => _spring.x(t * .52);
}

class IrisGrid {
  IrisGrid(
    List<IrisSlot> slots,
    Size size, {
    required bool warning,
    required double scale,
    bool overview = false,
    bool editing = false,
  }) {
    final wide = size.width >= 780;
    final rowMetrics =
        overview &&
        !editing &&
        !wide &&
        slots.length >= 3 &&
        slots[0].module == IrisModule.speed &&
        slots[1].module == IrisModule.connections &&
        slots[2].module == IrisModule.traffic &&
        slots.take(3).every((s) => s.tier != IrisTier.large);
    final columns = wide || rowMetrics ? 4 : 2;
    final gap = wide ? 10.0 : 8.0;
    final unit = (size.width + gap) / columns;
    final offset = warning ? 36.0 : 0.0;
    hero = Rect.fromLTWH(
      0,
      offset,
      size.width,
      (overview
              ? (size.height -
                        offset -
                        (rowMetrics
                                ? 216
                                : size.height < 616
                                ? 256
                                : 296) *
                            scale)
                    .clamp(280.0, 520.0)
              : 248) *
          scale,
    );
    var y = hero.bottom + gap;
    var column = 0;
    var row = 0.0;
    var last = hero.bottom;
    if (last > size.height) first = 'M01';
    for (final slot in slots) {
      final span =
          rowMetrics &&
              slot.module.columns == 2 &&
              slot.module != IrisModule.speed
          ? 4
          : wide &&
                (slot.module == IrisModule.groups ||
                    slot.module == IrisModule.subscription)
          ? 4
          : slot.module.columns;
      if (column + span > columns) {
        y += row + gap;
        column = 0;
        row = 0;
      }
      final h =
          (rowMetrics && slots.take(3).contains(slot)
              ? 80
              : overview &&
                    slot.module == IrisModule.groups &&
                    slot.tier == IrisTier.medium
              ? 56
              : overview &&
                    slot.module == IrisModule.speed &&
                    slot.tier == IrisTier.medium
              ? 96
              : slot.tier.height) *
          scale;
      final rect = Rect.fromLTWH(column * unit, y, unit * span - gap, h);
      rects[slot.module] = rect;
      if (rect.bottom > size.height) first ??= slot.module.id;
      last = math.max(last, rect.bottom);
      row = math.max(row, h);
      column += span;
    }
    height = last;
    excess = math.max(0, (last - size.height).ceil());
  }
  late final Rect hero;
  late final double height;
  late final int excess;
  String? first;
  final rects = <IrisModule, Rect>{};
}

class IrisBoard extends ConsumerStatefulWidget {
  const IrisBoard({
    super.key,
    required this.controller,
    required this.active,
    required this.alert,
    required this.hero,
    required this.tile,
  });
  final ScrollController controller;
  final bool active;
  final Widget? alert;
  final Widget hero;
  final Widget Function(IrisSlot slot) tile;
  @override
  ConsumerState<IrisBoard> createState() => _IrisBoardState();
}

class _IrisBoardState extends ConsumerState<IrisBoard> {
  List<IrisSlot>? draft;
  IrisGlobeLayout calibration = const IrisGlobeLayout();
  void configure(IrisGlobeLayout value) => setState(() => calibration = value);
  bool reset = false;
  bool adding = false;
  bool get editing => draft != null;
  void move(IrisModule module, int to) {
    setState(() {
      final slots = draft!;
      final from = slots.indexWhere((e) => e.module == module);
      final item = from < 0
          ? (module: module, tier: module.initial)
          : slots.removeAt(from);
      slots.insert(to.clamp(0, slots.length), item);
    });
  }

  void add(IrisModule m) {
    move(m, draft!.length);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.controller.hasClients) return;
      final end = widget.controller.position.maxScrollExtent;
      if (context.disableAnimations) {
        widget.controller.jumpTo(end);
      } else {
        widget.controller.animateTo(
          end,
          duration: IrisMotion.expand,
          curve: IrisMotion.reveal,
        );
      }
    });
  }

  ValueChanged<bool>? _visibility;
  void finish() {
    _visibility?.call(false);
    _visibility = null;
    setState(() => draft = null);
  }

  @override
  void dispose() {
    final restore = _visibility;
    if (restore != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => restore(false));
    }
    super.dispose();
  }

  void save() {
    ref
        .read(appSettingProvider.notifier)
        .update(
          (state) => state.copyWith(
            irisGlobeLayout: calibration,
            irisOverviewModules: writeSlots(
              draft!,
              reset ? null : state.irisOverviewModules,
            ),
          ),
        );
    finish();
  }

  List<IrisSlot> _defaults(Size size, bool wide) {
    final roomy = wide && size.height >= (widget.alert == null ? 686 : 722);
    return [
      for (final slot in defaultSlots([
        IrisModule.speed,
        IrisModule.connections,
        IrisModule.traffic,
        IrisModule.groups,
        IrisModule.subscription,
      ]))
        if (roomy && slot.module == IrisModule.groups)
          (module: slot.module, tier: IrisTier.large)
        else if (roomy && slot.module.initial == IrisTier.small)
          (module: slot.module, tier: IrisTier.medium)
        else if (!wide &&
            size.height < (widget.alert == null ? 616 : 652) &&
            (slot.module == IrisModule.groups ||
                slot.module == IrisModule.speed))
          (module: slot.module, tier: IrisTier.small)
        else
          slot,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final mobile = ViewScope.isMobileOf(context);
    final saved = ref.watch(
      appSettingProvider.select((s) => s.irisOverviewModules),
    );
    final layout = editing
        ? calibration
        : ref.watch(appSettingProvider.select((s) => s.irisGlobeLayout));
    final top = MediaQuery.paddingOf(context).top;
    final bottom = context.bottomInset;
    final scale = math.max(
      1.0,
      MediaQuery.textScalerOf(context).scale(16) / 16,
    );
    return StreamBuilder<bool>(
      stream: batteryOptimization?.powerSaver,
      builder: (_, snapshot) => GlobeScope(
        light: Platform.numberOfProcessors <= 4 || snapshot.data == true,
        layout: layout,
        change: editing ? configure : null,
        child: LayoutBuilder(
          builder: (context, box) {
            final margin =
                (box.maxHeight - top - bottom - 540).clamp(0.0, 16.0) / 2;
            final insets = EdgeInsets.fromLTRB(
              mobile ? 12 : 24,
              top + margin,
              mobile ? 12 : 24,
              bottom + margin,
            );
            final size = Size(
              math.min(1220, box.maxWidth - insets.horizontal),
              box.maxHeight - insets.vertical,
            );
            final wide = size.width >= 780;
            final allSlots =
                draft ??
                (saved == null ? _defaults(size, wide) : readSlots(saved));
            final slots = editing
                ? allSlots
                : [
                    for (final slot in allSlots)
                      if (layout.level(anchorOf(slot.module)) != 'hidden') slot,
                  ];
            final missing = [
              for (final m in IrisModule.values)
                if (m.legacy == null &&
                    m != IrisModule.alerts &&
                    !slots.any((e) => e.module == m))
                  m,
            ];
            final grid = IrisGrid(
              slots,
              size,
              warning: widget.alert != null,
              overview: true,
              editing: editing,
              scale: scale,
            );
            void edit() {
              _visibility = context
                  .getInheritedWidgetOfExactType<CalibrationHost>()
                  ?.onEditing;
              _visibility?.call(true);
              setState(() {
                calibration = layout;
                reset = false;
                adding = false;
                draft = [...allSlots];
              });
            }

            final strings = context.appLocalizations;
            final message = grid.first == null
                ? strings.irisFits
                : '${grid.first} · ${strings.irisOverflow} +${grid.excess} dp';
            return Padding(
              padding: insets,
              child: Column(
                children: [
                  if (editing)
                    IrisEditBar(
                      message: message,
                      onCancel: finish,
                      onReset: () => setState(() {
                        calibration = const IrisGlobeLayout();
                        reset = true;
                        draft = _defaults(size, wide);
                      }),
                      onSave: save,
                      onAdd: missing.isEmpty
                          ? null
                          : () => setState(() => adding = !adding),
                      onImport: saved != null
                          ? null
                          : () {
                              final settings = ref.read(appSettingProvider);
                              setState(
                                () => draft = importSlots(
                                  wide
                                      ? settings.dashboardSlots
                                      : settings.dashboardWidgets,
                                ),
                              );
                            },
                    ),
                  Expanded(
                    key: const ValueKey('iris-scroll'),
                    child: Scrollbar(
                      controller: widget.controller,
                      thumbVisibility: !mobile,
                      child: SingleChildScrollView(
                        controller: widget.controller,
                        child: Center(
                          child: SizedBox(
                            width: size.width,
                            height: grid.height,
                            child: Stack(
                              children: [..._frames(grid, slots, edit, layout)],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (editing)
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 1, end: 0),
                      duration: context.motionDuration(IrisMotion.expand),
                      curve: IrisMotion.enter,
                      builder: (_, v, child) => FractionalTranslation(
                        translation: Offset(0, v),
                        child: child,
                      ),
                      child: DefaultTextStyle(
                        style: AppTextStyle.footnote
                            .of(context)
                            .copyWith(color: context.colorScheme.onSurface),
                        child: CalibrationBar(
                          onLayout: () {
                            final position = widget.controller.position;
                            final target =
                                position.pixels > grid.hero.bottom / 2
                                ? 0.0
                                : math.min(
                                    grid.hero.bottom,
                                    position.maxScrollExtent,
                                  );
                            if (context.disableAnimations) {
                              position.jumpTo(target);
                            } else {
                              position.animateTo(
                                target,
                                duration: IrisMotion.expand,
                                curve: IrisMotion.reveal,
                              );
                            }
                          },
                          layout: layout,
                          slots: slots,
                          change: configure,
                        ),
                      ),
                    ),
                  if (editing)
                    IrisTray(missing: missing, open: adding, onAdd: add),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Iterable<Widget> _frames(
    IrisGrid grid,
    List<IrisSlot> slots,
    VoidCallback edit,
    IrisGlobeLayout layout,
  ) {
    final strings = context.appLocalizations;
    return [
      if (widget.alert case final alert?)
        Positioned(top: 0, left: 0, right: 0, height: 36, child: alert),
      Positioned.fromRect(
        key: const ValueKey('M01'),
        rect: grid.hero,
        child: IrisFrame(
          index: 0,
          muted: !widget.active || editing,
          editing: editing,
          onEdit: edit,
          child: Stack(
            fit: StackFit.expand,
            children: [
              widget.hero,
              if (!editing)
                Positioned(
                  right: 2,
                  top: 0,
                  child: GlobeArrival(
                    GlobeBeat.status,
                    child: IrisTool(
                      label: strings.irisCalibrate,
                      glyph: AppGlyphs.edit,
                      onTap: edit,
                    ),
                  ),
                ),
              if (editing)
                Positioned(
                  right: 12,
                  top: 10,
                  child: Text('M01', style: AppTextStyle.caption1.of(context)),
                ),
            ],
          ),
        ),
      ),
      for (final (i, slot) in slots.indexed)
        AnimatedPositioned(
          key: ValueKey(slot.module),
          top: grid.rects[slot.module]!.top,
          left: grid.rects[slot.module]!.left,
          duration: context.motionDuration(const Duration(milliseconds: 520)),
          curve: const _ReorderCurve(),
          child: SizedBox.fromSize(
            size: grid.rects[slot.module]!.size,
            child: GlobeArrival(
              slot.module == IrisModule.groups ||
                      slot.module == IrisModule.subscription
                  ? GlobeBeat.ribbon
                  : GlobeBeat.metric,
              child: IrisFrame(
                index: i + 1,
                muted: !widget.active || editing,
                editing: editing,
                onEdit: edit,
                controls: !editing
                    ? null
                    : IrisHandle(
                        slot: slot,
                        index: i,
                        length: slots.length,
                        onMove: move,
                        onRemove: () => setState(() => draft!.remove(slot)),
                        onResize: (tier) => setState(
                          () => draft![i] = (module: slot.module, tier: tier),
                        ),
                      ),
                child: Opacity(
                  opacity: layout.level(anchorOf(slot.module)) == 'hidden'
                      ? .28
                      : 1,
                  child: FractionallySizedBox(
                    widthFactor:
                        layout.level(anchorOf(slot.module)) == 'compact'
                        ? .84
                        : 1,
                    child: widget.tile(slot),
                  ),
                ),
              ),
            ),
          ),
        ),
    ];
  }
}
