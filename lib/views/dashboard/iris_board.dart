import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/plugins/battery.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../iris_motion.dart';
import 'globe_arrival.dart';
import 'globe_calibration.dart';
import 'iris_blueprint.dart';
import 'iris_calibration_panel.dart';
import 'iris_modules.dart';
import 'iris_paper.dart';

bool globeLightMode(int cores, bool? powerSaver) =>
    cores <= 4 || powerSaver == true;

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
    final gap = editing || wide ? 10.0 : 8.0;
    final unit = (size.width + gap) / columns;
    final offset = warning ? 36.0 : 0.0;
    var y = gap;
    var column = 0;
    var row = 0.0;
    var last = 0.0;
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
          (editing
              ? slot.tier.height
              : rowMetrics && slots.take(3).contains(slot)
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

      last = math.max(last, rect.bottom);
      row = math.max(row, h);
      column += span;
    }
    final heroHeight = editing
        ? (size.height * .43).clamp(324.0, 360.0) * scale
        : overview
        ? (size.height - offset - last).clamp(280.0 * scale, 520.0 * scale)
        : 248.0 * scale;
    hero = Rect.fromLTWH(0, offset, size.width, heroHeight);
    if (hero.bottom > size.height) first = 'M01';
    rects.updateAll((module, rect) {
      final placed = rect.translate(0, hero.bottom);
      if (placed.bottom > size.height) first ??= module.id;
      return placed;
    });
    height = hero.bottom + last;
    excess = math.max(0, (height - size.height).ceil());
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
  final preview = ValueNotifier(const IrisGlobeLayout());
  final reading = ValueNotifier<(double, double)>((0, 0));
  void updatePreview(IrisGlobeLayout value) {
    reading.value = (value.centerLon, value.centerLat);
    preview.value = value;
  }

  void changeLevel(IrisGlobeLayout value) =>
      setState(() => preview.value = value);
  IrisModule? selected;
  bool reset = false;
  IrisPanel page = IrisPanel.globe;
  void select(IrisPanel next) => setState(() => page = next);
  bool get editing => draft != null;
  void move(IrisModule module, int to) {
    setState(() {
      selected = module;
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
    preview.dispose();
    reading.dispose();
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
            irisGlobeLayout: preview.value,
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
      for (final slot in defaultSlots(irisDefaults))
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
        ? preview.value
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
        light: globeLightMode(Platform.numberOfProcessors, snapshot.data),
        layout: layout,
        change: editing ? updatePreview : null,
        child: LayoutBuilder(
          builder: (context, box) {
            final margin =
                (box.maxHeight - top - bottom - 540).clamp(0.0, 16.0) / 2;
            final insets = EdgeInsets.fromLTRB(
              editing
                  ? 18
                  : mobile
                  ? 12
                  : 24,
              top + margin,
              editing
                  ? 18
                  : mobile
                  ? 12
                  : 24,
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
            final missing = <IrisModule>[
              if (editing)
                for (final m in IrisModule.values)
                  if (m != IrisModule.alerts &&
                      !slots.any((e) => e.module == m))
                    m,
            ];
            final grid = IrisGrid(
              slots,
              editing ? Size(size.width, math.max(0, size.height - 82)) : size,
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
                updatePreview(layout);
                selected = null;
                reset = false;
                page = IrisPanel.globe;
                draft = saved == null
                    ? defaultSlots(irisDefaults)
                    : [...allSlots];
              });
            }

            return CustomPaint(
              foregroundPainter: editing ? const IrisPaper() : null,
              child: _board(
                context,
                insets: insets,
                grid: grid,
                slots: slots,
                layout: layout,
                missing: missing,
                size: size,
                scale: scale,
                mobile: mobile,
                canImport: saved == null,
                edit: edit,
              ),
            );
          },
        ),
      ),
    );
  }

  String _status(
    List<IrisSlot> slots,
    IrisGlobeLayout layout,
    Size size,
    double scale,
  ) {
    final strings = context.appLocalizations;
    final visible = slots
        .where((slot) => layout.level(anchorOf(slot.module)) != 'hidden')
        .toList();
    final status = IrisGrid(
      visible,
      Size(size.width, math.max(0, size.height - 82)),
      warning: widget.alert != null,
      overview: true,
      editing: true,
      scale: scale,
    );
    final first = visible
        .where((slot) => slot.module.id == status.first)
        .firstOrNull;
    return status.first == null
        ? strings.irisFits
        : '${first?.module.label(context) ?? strings.irisGlobe} · ${strings.irisOverflow} +${status.excess} dp';
  }

  Widget _board(
    BuildContext context, {
    required EdgeInsets insets,
    required IrisGrid grid,
    required List<IrisSlot> slots,
    required IrisGlobeLayout layout,
    required List<IrisModule> missing,
    required Size size,
    required double scale,
    required bool mobile,
    required bool canImport,
    required VoidCallback edit,
  }) {
    final row = 44.0 * scale;
    final height = math.min(
      math.max(52.0, (size.height - 82) * .55),
      switch (page) {
        IrisPanel.globe => 52 + row * 2,
        IrisPanel.visibility => 52 + row * 4,
        IrisPanel.add => MediaQuery.sizeOf(context).height * .26,
      },
    );
    return Padding(
      padding: insets,
      child: Center(
        child: SizedBox(
          width: size.width,
          child: Column(
            children: [
              if (editing)
                IrisEditBar(
                  message: _status(slots, layout, size, scale),
                  adding: page == IrisPanel.add,
                  onCancel: finish,
                  onReset: _reset,
                  onSave: save,
                  onAdd: missing.isEmpty && page != IrisPanel.add
                      ? null
                      : () => select(
                          page == IrisPanel.add
                              ? IrisPanel.globe
                              : IrisPanel.add,
                        ),
                  onImport: !canImport
                      ? null
                      : () => setState(() {
                          selected = null;
                          draft = importSlots([
                            for (final m in IrisModule.values)
                              if (m.legacy case final legacy?) legacy,
                          ]);
                          page = IrisPanel.globe;
                        }),
                ),
              Expanded(
                key: const ValueKey('iris-scroll'),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Scrollbar(
                      controller: widget.controller,
                      thumbVisibility: !mobile,
                      child: SingleChildScrollView(
                        controller: widget.controller,
                        padding: EdgeInsets.only(
                          bottom: editing
                              ? math.max(
                                  height + 10,
                                  size.height - grid.height + grid.hero.bottom,
                                )
                              : context.bottomInset > 0
                              ? IrisSpace.dockBreathing
                              : 0,
                        ),
                        child: SizedBox(
                          height: grid.height,
                          child: Stack(
                            children: _frames(
                              grid,
                              slots,
                              edit,
                              layout,
                            ).toList(),
                          ),
                        ),
                      ),
                    ),
                    if (editing)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: IrisCalibrationPanel(
                          page: page,
                          select: select,
                          preview: preview,
                          slots: slots,
                          missing: missing,
                          onAdd: add,
                          onLayout: () => jump(grid),
                          change: changeLevel,
                          rowHeight: row,
                          height: height,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _reset() => setState(() {
    updatePreview(initialGlobeLayout);
    selected = null;
    reset = true;
    draft = defaultSlots(irisDefaults);
    page = IrisPanel.globe;
  });

  void jump(IrisGrid grid) {
    final position = widget.controller.position;
    final end = math.min(grid.hero.bottom, position.maxScrollExtent);
    final target = position.pixels > end / 2 ? 0.0 : end;
    if (context.disableAnimations) {
      position.jumpTo(target);
    } else {
      position.animateTo(
        target,
        duration: IrisMotion.expand,
        curve: IrisMotion.reveal,
      );
    }
  }

  Widget _hero() {
    if (!editing) return widget.hero;
    return ValueListenableBuilder(
      valueListenable: preview,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 44),
        child: widget.hero,
      ),
      builder: (context, value, child) => GlobeScope(
        layout: value,
        change: updatePreview,
        reading: reading,
        child: child!,
      ),
    );
  }

  bool _reading(IrisSlot slot) => switch (slot.module) {
    IrisModule.speed || IrisModule.subscription || IrisModule.groups => true,
    _ => false,
  };

  Widget _tile(IrisSlot slot) {
    final tile = widget.tile(slot);
    final legacy = slot.module.legacy != null;
    if (editing && _reading(slot)) return tile;
    if (!legacy && editing && slot.tier == IrisTier.small) {
      return FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: slot.module.columns * 84.0,
          height: 56,
          child: tile,
        ),
      );
    }
    if (!legacy || !editing && slot.tier == IrisTier.large) return tile;
    return FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(width: 320, height: 184, child: tile),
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
          muted: !editing && !widget.active,
          editing: editing,
          onEdit: edit,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _hero(),
              if (editing)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 0,
                  child: IrisComposition(preview: preview, reading: reading),
                ),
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
            ],
          ),
        ),
      ),
      for (final (i, slot) in slots.indexed)
        AnimatedPositioned(
          key: ValueKey(slot.module),
          top: grid.rects[slot.module]!.top,
          left: grid.rects[slot.module]!.left,
          duration: context.motionDuration(
            editing ? IrisMotion.leave : IrisMotion.expand,
          ),
          curve: editing ? IrisHandle.settle : IrisMotion.enter,
          child: SizedBox.fromSize(
            size: grid.rects[slot.module]!.size,
            child: Opacity(
              opacity: layout.level(anchorOf(slot.module)) == 'hidden'
                  ? .65
                  : 1,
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
                          selected: selected == slot.module,
                          select: () => setState(() => selected = slot.module),
                          inline: _reading(slot),
                          level: layout.level(anchorOf(slot.module)),
                          cycle: () => changeLevel(
                            preview.value.cycle(anchorOf(slot.module)),
                          ),
                          summary: _reading(slot) || slot.tier == IrisTier.small
                              ? _tile(slot)
                              : null,
                          index: i,
                          length: slots.length,
                          onMove: move,
                          onRemove: () => setState(() {
                            if (selected == slot.module) selected = null;
                            draft!.remove(slot);
                          }),
                          onResize: (tier) => setState(
                            () => draft![i] = (module: slot.module, tier: tier),
                          ),
                        ),
                  child:
                      editing && (_reading(slot) || slot.tier == IrisTier.small)
                      ? const SizedBox.shrink()
                      : FractionallySizedBox(
                          widthFactor:
                              layout.level(anchorOf(slot.module)) == 'compact'
                              ? .84
                              : 1,
                          child: _tile(slot),
                        ),
                ),
              ),
            ),
          ),
        ),
    ];
  }
}
