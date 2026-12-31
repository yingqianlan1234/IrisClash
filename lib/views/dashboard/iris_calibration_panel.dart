import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'globe_calibration.dart';
import 'iris_blueprint.dart';
import 'iris_glass.dart';
import 'iris_modules.dart';

class IrisCalibrationPanel extends ConsumerStatefulWidget {
  const IrisCalibrationPanel({
    super.key,
    required this.snapshot,
    required this.light,
    required this.animation,
  });
  final ui.Image snapshot;
  final bool light;
  final Animation<double> animation;
  @override
  ConsumerState<IrisCalibrationPanel> createState() =>
      _IrisCalibrationPanelState();
}

class _IrisCalibrationPanelState extends ConsumerState<IrisCalibrationPanel> {
  late final initial = ref.read(appSettingProvider);
  late final original = overviewSlots(initial.irisOverviewModules);
  late List<IrisSlot> slots = [...original];
  late IrisGlobeLayout layout = initial.irisGlobeLayout;
  IrisModule? expanded;
  String query = '';
  late final scroll = sheetScrollController(context);
  bool get dirty =>
      !listEquals(slots, original) || layout != initial.irisGlobeLayout;
  bool hidden(IrisModule m) => layout.level(anchorOf(m)) == 'hidden';
  void option(String name, String value) => setState(
    () => layout = layout.copyWith(anchors: {...layout.anchors, name: value}),
  );
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Future<void> back() async {
    if (!dirty ||
        await dialogs.showMessage(
              context: context,
              message: TextSpan(text: context.appLocalizations.discardChanges),
              destructive: true,
            ) ==
            true) {
      if (mounted) Navigator.of(context).pop();
    }
  }

  Future<void> save() async {
    const status = IrisModule.status;
    final missing = !slots.any((item) => item.module == status);
    if (missing || hidden(status)) {
      if (await dialogs.showMessage(
                context: context,
                message: TextSpan(text: context.appLocalizations.irisRestore),
                confirmText: context.appLocalizations.restore,
              ) !=
              true ||
          !mounted) {
        return;
      }
      if (missing) slots.insert(0, (module: status, tier: status.initial));
      option(anchorOf(status), 'full');
    }
    ref
        .read(appSettingProvider.notifier)
        .update(
          (state) => state.copyWith(
            irisGlobeLayout: layout,
            irisOverviewModules: writeSlots(slots, state.irisOverviewModules),
          ),
        );
    Navigator.of(context).pop();
  }

  void move(IrisSlot item, int to) {
    if (to < 0 || to >= slots.length) return;
    setState(() {
      slots.remove(item);
      slots.insert(to, item);
    });
  }

  String fold(String text) =>
      text.toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');
  bool matches(IrisModule m, bool candidate) {
    final s = context.appLocalizations;
    return query.isEmpty ||
        [
          m.label(context),
          if (candidate)
            s.add
          else ...[
            s.remove,
            hidden(m) ? s.show : s.irisHide,
            s.size,
            s.irisUp,
            s.irisDown,
          ],
          if (m == IrisModule.speed) ...[
            s.irisInterval,
            s.irisUnit,
            s.networkSpeed,
          ],
        ].any((label) => fold(label).contains(query));
  }

  Widget parameters(IrisSlot item) {
    final s = context.appLocalizations;
    final anchors = layout.anchors;
    final index = slots.indexOf(item);
    Widget row(String label, Widget control) => Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: glassText(context, 15, false, context.colorScheme.irisInk1),
          ),
        ),
        control,
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(left: 36, bottom: 6),
      child: Column(
        children: [
          if (item.module == IrisModule.speed) ...[
            row(
              s.irisInterval,
              IrisChoice(
                choices: {
                  '1': s.irisSecond,
                  '2': s.secondsCount(2),
                  '5': s.secondsCount(5),
                },
                value: anchors['interval'] ?? '1',
                onSelect: (v) => option('interval', v),
              ),
            ),
            row(
              s.irisUnit,
              IrisChoice(
                choices: const {'MB/s': 'MB/s', 'KB/s': 'KB/s'},
                value: anchors['unit'] ?? 'MB/s',
                onSelect: (v) => option('unit', v),
              ),
            ),
          ] else ...[
            row(
              s.irisVisibility,
              IrisChoice(
                choices: {
                  'full': s.irisFull,
                  'hidden': s.irisHidden,
                  if (item.module == IrisModule.subscription ||
                      item.module == IrisModule.groups)
                    'compact': s.irisCompact,
                },
                value:
                    layout.level(anchorOf(item.module)) == 'compact' &&
                        item.module != IrisModule.subscription &&
                        item.module != IrisModule.groups
                    ? 'full'
                    : layout.level(anchorOf(item.module)),
                onSelect: (v) => option(anchorOf(item.module), v),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (index > 0)
                  IrisTool(
                    label: s.irisUp,
                    glyph: AppGlyphs.arrowUp,
                    text: true,
                    width: 88,
                    onTap: () => move(item, index - 1),
                  ),
                if (index < slots.length - 1)
                  IrisTool(
                    label: s.irisDown,
                    glyph: AppGlyphs.arrowDown,
                    text: true,
                    width: 88,
                    onTap: () => move(item, index + 1),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget command(IrisSlot item, int index, double width, double height) {
    final m = item.module;
    final s = context.appLocalizations;
    final tiers = m.tiers(MediaQuery.sizeOf(context).width);
    final open = expanded == m;
    final ink = context.colorScheme.irisInk1;
    final name = m.label(context);
    return DecoratedBox(
      key: ValueKey(m),
      decoration: ShapeDecoration(
        shape: AppShape.all(controlCorner),
        gradient: open
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  ink.withValues(alpha: .14),
                  ink.withValues(alpha: .035),
                ],
              )
            : null,
      ),
      child: Column(
        children: [
          SizedBox(
            height: height,
            child: Row(
              children: [
                IrisHandle(
                  index: index,
                  name: name,
                  move: (delta) => move(item, slots.indexOf(item) + delta),
                ),
                Expanded(
                  child: PressRegion(
                    onTap: () => setState(() => expanded = open ? null : m),
                    child: SizedBox(
                      height: height,
                      child: Row(
                        spacing: 8,
                        children: [
                          if (width > 350)
                            GlyphIcon(
                              m.icon,
                              size: 16,
                              color: glassMuted(context),
                            ),
                          Expanded(
                            child: Text(
                              name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: glassText(
                                context,
                                15,
                                true,
                                hidden(m) ? glassMuted(context) : ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IrisChoice(
                  choices: {
                    for (final tier in tiers)
                      tier: switch (tier) {
                        IrisTier.small => s.irisSmall,
                        IrisTier.medium => s.irisMedium,
                        IrisTier.large => s.large,
                      },
                  },
                  value: tiers.contains(item.tier) ? item.tier : m.initial,
                  onSelect: (tier) => setState(
                    () => slots[slots.indexOf(item)] = (module: m, tier: tier),
                  ),
                ),
                IrisTool(
                  label: hidden(m) ? s.show : s.irisHide,
                  glyph: hidden(m) ? AppGlyphs.eyeOff : AppGlyphs.eye,
                  onTap: () =>
                      option(anchorOf(m), hidden(m) ? 'full' : 'hidden'),
                ),
                IrisTool(
                  label: s.remove,
                  glyph: AppGlyphs.remove,
                  onTap: () => setState(() {
                    slots.remove(item);
                    if (open) expanded = null;
                  }),
                ),
              ],
            ),
          ),
          if (open) parameters(item),
        ],
      ),
    );
  }

  Widget list(double width, bool phone) {
    final s = context.appLocalizations;
    final row = phone ? 64.0 : 58.0;
    final visible = slots.where((item) => matches(item.module, false)).toList();
    final candidates =
        <IrisModule>{
          IrisModule.connections,
          IrisModule.groups,
          ...IrisModule.values,
        }.where(
          (m) =>
              m != IrisModule.alerts &&
              !slots.any((item) => item.module == m) &&
              matches(m, true),
        );
    return CustomScrollView(
      controller: scroll,
      slivers: [
        SliverPrismReorderableList(
          estimatedItemExtent: row,
          itemCount: visible.length,
          onReorderItem: (a, b) => move(visible[a], slots.indexOf(visible[b])),
          itemBuilder: (context, index) =>
              command(visible[index], index, width, row),
          proxyDecorator: (child, index, animation) => commonProxyDecorator(
            DecoratedBox(
              decoration: ShapeDecoration(
                shape: AppShape.all(controlCorner),
                color: context.colorScheme.irisSurface,
              ),
              child: child,
            ),
            index,
            animation,
          ),
        ),
        SliverList.list(
          children: [
            for (final m in candidates)
              SizedBox(
                height: row,
                child: Row(
                  children: [
                    SizedBox(
                      width: 44,
                      child: Center(
                        child: GlyphIcon(
                          m.icon,
                          size: 16,
                          color: glassMuted(context),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        m.label(context),
                        style: glassText(context, 15, true),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IrisTool(
                      label: s.add,
                      glyph: AppGlyphs.add,
                      text: true,
                      width: 96,
                      onTap: () => setState(() {
                        slots.add((module: m, tier: m.initial));
                        if (hidden(m)) {
                          layout = layout.copyWith(
                            anchors: {...layout.anchors}..remove(anchorOf(m)),
                          );
                        }
                      }),
                    ),
                  ],
                ),
              ),
            if (visible.isEmpty && candidates.isEmpty)
              Center(child: Text(s.noData, style: glassText(context))),
          ],
        ),
      ],
    );
  }

  Widget footer() {
    final s = context.appLocalizations;
    return Row(
      children: [
        Expanded(
          child: PopupAnchor(
            targetBuilder: (open) => PressRegion(
              onTap: open,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  s.irisEditLayout,
                  style: glassText(context, 13, true),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            popupBuilder: (_) => PopupMenu(
              items: [
                PopupMenuItem(
                  label: s.irisBackgroundMotion,
                  checked: layout.backgroundMotion,
                  onPressed: () => option(
                    BackdropMotion.key,
                    layout.backgroundMotion ? 'off' : 'on',
                  ),
                ),
                PopupMenuItem(
                  label: s.reset,
                  onPressed: () => setState(() {
                    slots = overviewSlots(null);
                    layout = layout.copyWith(
                      anchors: {...layout.anchors}
                        ..removeWhere(
                          (key, _) =>
                              IrisModule.values.any(
                                (m) => anchorOf(m) == key,
                              ) ||
                              key == 'unit' ||
                              key == 'interval' ||
                              key == BackdropMotion.key,
                        ),
                    );
                    expanded = null;
                  }),
                ),
                if (initial.irisOverviewModules == null)
                  PopupMenuItem(
                    label: s.irisImport,
                    onPressed: () => setState(() {
                      slots = [
                        ...defaultSlots(irisDefaults.take(3)),
                        ...importSlots(initial.dashboardWidgets),
                      ];
                      expanded = null;
                    }),
                  ),
              ],
            ),
          ),
        ),
        IrisTool(
          label: s.cancel,
          text: true,
          width: 68,
          onTap: () => Navigator.of(context).pop(),
        ),
        IrisTool(
          label: s.save,
          glyph: AppGlyphs.check,
          text: true,
          width: 88,
          onTap: save,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final phone = MediaQuery.sizeOf(context).width <= 600;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final line = context.colorScheme.irisInk1.withValues(alpha: .14);
    return PopScope(
      canPop: !dirty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) back();
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(
                sigmaX: 6,
                sigmaY: 6,
                tileMode: TileMode.clamp,
              ),
              child: RawImage(image: widget.snapshot, fit: BoxFit.cover),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(12, 12, 12, keyboard + 12),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 690,
                    maxHeight: phone ? 704 : 676,
                  ),
                  child: SlideTransition(
                    position: widget.animation.drive(
                      Tween(begin: const Offset(0, .035), end: Offset.zero),
                    ),
                    child: GlobeScope(
                      layout: layout,
                      change: null,
                      light: widget.light,
                      child: BackdropGroup(
                        child: IrisGlass(
                          GlassDepth.commands,
                          child: LayoutBuilder(
                            builder: (context, box) {
                              final x = phone ? 6.0 : 14.0;
                              return Column(
                                children: [
                                  SizedBox(
                                    height: math.min(72, box.maxHeight * .5),
                                    child: Center(
                                      child: SearchField(
                                        fill: Colors.transparent,
                                        hintText:
                                            context.appLocalizations.irisSearch,
                                        onChanged: (value) {
                                          setState(() => query = fold(value));
                                          if (scroll.hasClients) {
                                            scroll.jumpTo(0);
                                          }
                                        },
                                      ),
                                    ),
                                  ),
                                  ColoredBox(
                                    color: line,
                                    child: const SizedBox(
                                      height: 1,
                                      width: double.infinity,
                                    ),
                                  ),
                                  Expanded(
                                    child: Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: x,
                                        vertical: 10,
                                      ),
                                      child: list(box.maxWidth, phone),
                                    ),
                                  ),
                                  ColoredBox(
                                    color: line,
                                    child: const SizedBox(
                                      height: 1,
                                      width: double.infinity,
                                    ),
                                  ),
                                  SizedBox(
                                    height: math.min(64, box.maxHeight * .45),
                                    child: Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: x + 6,
                                      ),
                                      child: footer(),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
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
    );
  }
}
