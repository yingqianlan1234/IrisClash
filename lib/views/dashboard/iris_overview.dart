import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/mitm.dart';
import 'package:fl_clash/providers/outbound_ip.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/iris_theme.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'globe_arrival.dart';
import 'globe_calibration.dart';
import 'globe_scene.dart';
import 'grid.dart';
import 'iris_board.dart';
import 'iris_map.dart';
import 'iris_modules.dart';
import 'iris_overview_bands.dart';
import 'iris_readings.dart';
import 'iris_telemetry.dart';
import 'layout.dart';
import 'style.dart';
import 'widgets/config_warnings_status.dart';
import 'widgets/current_outbound.dart';
import 'widgets/current_outbound_toggle.dart';
import 'widgets/live_status.dart';
import 'widgets/live_status_builtin.dart';
import 'widgets/mitm_consent_status.dart';
import 'widgets/outbound_mode.dart' show changeOutboundMode;
import 'widgets/service_faults_status.dart';

export 'iris_overview_bands.dart' show IrisPrimaryExitCard;

part 'iris_overview_groups.dart';

bool _isBuiltinOnlyGroup(Group group) =>
    group.all.isNotEmpty &&
    group.all.every((proxy) => isBuiltinOutbound(proxy.name));

Group? resolveOverviewPrimaryGroup(
  Mode mode,
  List<Group> groups, {
  String? matchTarget,
}) {
  if (mode == Mode.direct || groups.isEmpty) return null;
  if (mode == Mode.global) {
    return groups
        .where((item) => item.name == GroupName.GLOBAL.name)
        .firstOrNull;
  }
  final ruleGroups = [
    for (final item in groups)
      if (item.name != GroupName.GLOBAL.name && item.hidden != true) item,
  ];
  if (ruleGroups.isEmpty) return null;
  if (matchTarget != null && matchTarget.isNotEmpty) {
    final matched = ruleGroups
        .where((item) => item.name == matchTarget)
        .firstOrNull;
    if (matched != null) return matched;
  }
  return ruleGroups.where((item) => !_isBuiltinOnlyGroup(item)).firstOrNull ??
      ruleGroups.first;
}

class IrisOverview extends ConsumerStatefulWidget {
  const IrisOverview({super.key, required this.controller});
  final ScrollController controller;
  @override
  ConsumerState<IrisOverview> createState() => _IrisOverviewState();
}

class _IrisOverviewState extends ConsumerState<IrisOverview> {
  final _groups = _OverviewGroups();

  @override
  Widget build(BuildContext context) {
    final active = ref.watch(isStartProvider);
    final paused = active && ref.watch(servicePausedProvider);
    final hasIssue =
        ref.watch(
          heldCoreStatusProvider.select((s) => s == CoreStatus.disconnected),
        ) ||
        ref.watch(serviceFaultsProvider.select((s) => s.isNotEmpty)) ||
        ref.watch(mitmModulesToAgreeProvider.select((s) => s.isNotEmpty)) ||
        ref.watch(liveConfigWarningGroupsProvider.select((s) => s.isNotEmpty));
    final wide = MediaQuery.sizeOf(context).width >= 828;
    return IrisBoard(
      controller: widget.controller,
      active: active && !paused,
      alert: hasIssue ? const _AnomalyStrip() : null,
      hero: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: 46,
            bottom: 12,
            left: 0,
            right: 0,
            child: GlobeArrival(GlobeBeat.globe, child: _map(true, wide)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            child: Consumer(
              builder: (context, ref, _) => _controls(context, ref, wide),
            ),
          ),
        ],
      ),
      tile: (slot) => Consumer(
        builder: (context, ref, _) => _tile(context, ref, slot, wide),
      ),
    );
  }

  ({
    bool active,
    bool paused,
    Mode mode,
    Group? group,
    String? node,
    String? target,
    int? delay,
    GlobeLink link,
    String status,
  })
  _exit(BuildContext context, WidgetRef ref, {required bool needsDelay}) {
    final active = ref.watch(isStartProvider);
    final paused = active && ref.watch(servicePausedProvider);
    final mode = _groups.modeOf(ref);
    final group = _groups.primary(ref);
    final node = group == null
        ? null
        : ref.watch(realSelectedProxyStateProvider(group.name)).proxyName;
    final isDirect = mode == Mode.direct;
    final hasExit = group != null && node != null && node.isNotEmpty;
    final target =
        active && !paused && !isDirect && hasExit && !isBuiltinOutbound(node)
        ? node
        : null;
    final delay = !needsDelay || isDirect || !hasExit
        ? null
        : ref.watch(delayProvider(proxyName: node, testUrl: group.testUrl));
    final (link, status) = _connection(
      context,
      ref,
      active,
      paused,
      target,
      group,
    );

    return (
      active: active,
      paused: paused,
      mode: mode,
      group: group,
      node: node,
      target: target,
      delay: delay,
      link: link,
      status: status,
    );
  }

  Widget _map(bool embedded, bool wide) => Consumer(
    builder: (context, ref, _) {
      final data = _exit(context, ref, needsDelay: embedded);
      final map = _ExitMap(
        link: data.link,
        delay: data.delay,
        embedded: embedded,
        node: data.target,
        mode: data.mode,
        active: data.active,
        paused: data.paused,
        available:
            data.mode == Mode.direct ||
            data.group != null && (data.node?.isNotEmpty ?? false),
      );
      return wide ? Center(child: map) : map;
    },
  );

  Widget _controls(BuildContext context, WidgetRef ref, bool wide) {
    final data = _exit(context, ref, needsDelay: true);
    final (
      :active,
      :paused,
      :mode,
      :group,
      :node,
      :delay,
      :status,
      target: _,
      link: _,
    ) = data;
    final strings = context.appLocalizations;
    final isDirect = mode == Mode.direct;
    final hasExit = group != null && node != null && node.isNotEmpty;
    late final labels = _groups.labels(ref);
    final exit = isDirect
        ? strings.direct
        : hasExit
        ? node
        : strings.noData;
    final groupTitle = isDirect
        ? strings.outboundMode
        : group?.name ??
              (mode == Mode.global
                  ? GroupName.GLOBAL.name
                  : strings.outboundExit);
    return IgnorePointer(
      ignoring: GlobeScope.of(context)?.change != null,
      child: _PrimaryControlAxis(
        wide: wide,
        active: active,
        paused: paused,
        mode: mode,
        status: status,
        groupTitle: groupTitle,
        groupLabel: isDirect || group == null
            ? null
            : labels.groupOf(group.name),
        exit: exit,
        exitLabel: isDirect || !hasExit
            ? null
            : labels.nodeOf(node, groupName: group.name),
        delay: delay,
        onOpenNodes: () => _openNodes(ref, group?.name),
      ),
    );
  }

  (GlobeLink, String) _connection(
    BuildContext context,
    WidgetRef ref,
    bool active,
    bool paused,
    String? target,
    Group? group,
  ) {
    final strings = context.appLocalizations;
    final service = ref.watch(androidServiceViewProvider);
    final last = service.last;
    final core = ref.watch(coreStatusProvider);
    final connecting =
        active &&
        !paused &&
        (core == CoreStatus.connecting ||
            service.known && last?.settled == false && last?.wanted == true);
    final link = globeLink(
      active: active && !paused,
      retrying: !service.known && last?.wanted == true && last?.run != null,
      connected:
          !connecting &&
          (last == null
              ? core == CoreStatus.connected
              : service.known && last.run != null),
      probing:
          target != null &&
          (ref.watch(
                outboundIpProbeProvider.select(
                  (state) => state.isLoading(target),
                ),
              ) ||
              ref.watch(
                    delayTestPhaseProvider(
                      proxyName: target,
                      testUrl: group?.testUrl,
                    ),
                  ) ==
                  DelayTestPhase.running),
    );
    final status = link == GlobeLink.reconnecting
        ? strings.irisReconnecting
        : link == GlobeLink.probing
        ? strings.irisProbing
        : connecting
        ? strings.connecting
        : paused
        ? strings.suspended
        : active
        ? strings.connected
        : strings.disconnected;
    return (link, status);
  }

  Widget _tile(BuildContext context, WidgetRef ref, IrisSlot slot, bool wide) {
    final strings = context.appLocalizations;
    late final displayGroups = _groups.display(ref);
    return switch (slot.module) {
      IrisModule.speed => const IrisSpeed(),
      IrisModule.traffic => const IrisTraffic(),
      IrisModule.connections => const IrisConnections(),
      IrisModule.subscription => IrisSubscriptionBand(groups: displayGroups),
      IrisModule.groups =>
        displayGroups.isEmpty
            ? Align(
                alignment: GlobeScope.of(context)?.change != null
                    ? Alignment.centerLeft
                    : Alignment.center,
                child: Text(
                  strings.proxyGroupsAfterStart,
                  style: DashboardText.label(context),
                ),
              )
            : IrisGroupQuickStrip(
                groups: displayGroups,
                labelCatalog: _groups.labels(ref),
                wide: wide,
                limit: wide
                    ? 5
                    : switch (slot.tier) {
                        IrisTier.small => 2,
                        IrisTier.medium => 4,
                        IrisTier.large => 6,
                      },
                onAll: () => _openNodes(ref, null),
                onOpenGroup: (name) => _openNodes(ref, name),
              ),
      IrisModule.map => _map(false, true),
      IrisModule.rules => const IrisRuleHits(),
      IrisModule.delays => IrisDelays(group: _groups.primary(ref)),
      IrisModule.system => const IrisSystem(),
      IrisModule.alerts => const SizedBox.shrink(),
      IrisModule.takeover ||
      IrisModule.memory ||
      IrisModule.lan ||
      IrisModule.today ||
      IrisModule.services => DashboardDensityScope(
        density: DashboardDensity.compact,
        scale: MediaQuery.textScalerOf(context).scale(1),
        child: slot.module.legacy!.gridCard(gap: 8),
      ),
    };
  }

  void _openNodes(WidgetRef ref, String? name) {
    if (name != null) {
      ref.read(proxiesActionProvider.notifier).updateCurrentUnfoldSet({name});
    }
    ref.read(currentPageLabelProvider.notifier).toPage(PageLabel.proxies);
  }
}

class _PrimaryControlAxis extends ConsumerWidget {
  const _PrimaryControlAxis({
    required this.wide,
    required this.active,
    required this.paused,
    required this.mode,
    required this.status,
    required this.groupTitle,
    required this.groupLabel,
    required this.exit,
    required this.exitLabel,
    required this.delay,
    required this.onOpenNodes,
  });

  final bool wide;
  final bool active;
  final bool paused;
  final Mode mode;
  final String status;
  final String groupTitle;
  final IrisLabelData? groupLabel;
  final String exit;
  final IrisLabelData? exitLabel;
  final int? delay;
  final VoidCallback onOpenNodes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = context.colorScheme;
    final isDirect = mode == Mode.direct;
    final scope = GlobeScope.of(context);
    final layout = scope?.layout;
    Widget anchor(String key, Widget child) {
      final level = layout?.level(key);
      if (level == 'hidden' && scope?.change == null) {
        return const SizedBox.shrink();
      }
      if (level == 'hidden') {
        return Stack(
          alignment: Alignment.center,
          children: [
            Opacity(opacity: .65, child: child),
            DecoratedBox(
              decoration: ShapeDecoration(
                shape: AppShape.sm,
                color: SurfaceLevel.card.colorOf(scheme),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  context.appLocalizations.irisHidden,
                  style: AppTextStyle.caption1.of(context, emphasized: true),
                ),
              ),
            ),
          ],
        );
      }
      return Transform.scale(scale: level == 'compact' ? .83 : 1, child: child);
    }

    final limb = layout?.limb == true;
    final titleSize = limb
        ? 30.0
        : wide
        ? 46.0
        : 22.0;
    final destination = GlobeArrival(
      GlobeBeat.control,
      child: anchor(
        'exit',
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? 390 : 320),
          child: IrisPrimaryExitCard(
            isDirect: isDirect,
            groupTitle: groupTitle,
            groupLabel: groupLabel,
            exit: exit,
            exitLabel: exitLabel,
            delay: delay,
            onTap: onOpenNodes,
          ),
        ),
      ),
    );
    final power = GlobeArrival(
      GlobeBeat.control,
      child: IrisPowerSwitch(
        running: active,
        suspended: paused,
        accent: isDirect
            ? scheme.irisInk1
            : (delay ?? 0) >= GlobeMotion.slowDelay
            ? scheme.irisWarn
            : mode == Mode.global
            ? scheme.irisAccent2
            : scheme.irisAccent,
      ),
    );
    final modes = GlobeArrival(
      GlobeBeat.mode,
      child: anchor(
        'mode',
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: limb ? 280 : 390),
          child: _HairlineModeSwitcher(mode: mode),
        ),
      ),
    );
    final heading = irisStatusHeading(
      context,
      limb: limb,
      active: active,
      paused: paused,
      mode: mode,
      status: status,
      titleSize: titleSize,
    );
    if (limb) {
      return HorizonBuoys(
        heading: heading,
        modes: modes,
        destination: destination,
        power: power,
      );
    }
    return Column(
      children: [
        heading,
        const Spacer(),
        destination,
        const SizedBox(height: 8),
        power,
        const SizedBox(height: 8),
        modes,
      ],
    );
  }
}

class _HairlineModeSwitcher extends ConsumerWidget {
  const _HairlineModeSwitcher({required this.mode});

  final Mode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = context.appLocalizations;
    final noProfile = ref.watch(
      currentProfileProvider.select((profile) => profile == null),
    );
    if (noProfile) {
      return Text(
        strings.noProfileDirect,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: DashboardText.label(context),
      );
    }
    final scheme = context.colorScheme;
    return Semantics(
      label: strings.outboundMode,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: scheme.irisWell,
          shape: IrisRadius.trackShape(
            side: BorderSide(color: scheme.irisLineHairline, width: 1),
          ),
        ),
        child: SizedBox(
          height: IrisSpace.segTrackHeight,
          child: Padding(
            padding: const EdgeInsets.all(IrisSpace.segTrackPadding),
            child: Stack(
              fit: StackFit.expand,
              children: [
                IgnorePointer(
                  child: AnimatedAlign(
                    duration: context.motionDuration(IrisMotion.mid),
                    curve: IrisMotion.springCurve,
                    alignment: AlignmentDirectional(
                      Mode.values.indexOf(mode) - 1.0,
                      0,
                    ),
                    child: FractionallySizedBox(
                      widthFactor: 1 / 3,
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: scheme.irisSurface,
                          shape: IrisRadius.thumbShape(
                            side: BorderSide(
                              color: scheme.irisLineThumb,
                              width: 1,
                            ),
                          ),
                          shadows: IrisShadows.thumb(scheme.brightness),
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final item in Mode.values)
                      Expanded(
                        child: _ModeSegmentButton(
                          label: item.label,
                          selected: item == mode,
                          onTap: () => changeOutboundMode(ref, item),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeSegmentButton extends StatefulWidget {
  const _ModeSegmentButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_ModeSegmentButton> createState() => _ModeSegmentButtonState();
}

class _ModeSegmentButtonState extends State<_ModeSegmentButton> {
  bool _focused = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final bg = _hovered && !widget.selected
        ? scheme.irisSurfaceHover
        : Colors.transparent;
    final fg = widget.selected ? scheme.irisInk1 : scheme.irisInk2;
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      child: PressRegion(
        onTap: widget.onTap,
        onHover: (value) => setState(() => _hovered = value),
        onFocusChange: (value) => setState(() => _focused = value),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: bg,
            shape: IrisRadius.thumbShape(
              side: _focused
                  ? focusRingSide(
                      scheme,
                      fill: widget.selected ? scheme.irisSelectedBg : null,
                    )
                  : BorderSide.none,
            ),
          ),
          child: Center(
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: IrisTypography.sm(
                context,
                emphasized: widget.selected,
                color: fg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AnomalyStrip extends ConsumerWidget {
  const _AnomalyStrip();
  LiveStatus? _issue(WidgetRef ref) {
    return watchLiveStatuses(ref)
        .where(
          (item) =>
              item is CoreLiveStatus && item.phase == CoreStatus.disconnected ||
              item is ServiceFaultsStatus ||
              item is WarningsStatus ||
              item is MitmConsentStatus,
        )
        .firstOrNull;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final issue = _issue(ref);
    if (issue == null) return const SizedBox.shrink();
    final scheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: scheme.irisWarnTint,
          shape: IrisRadius.trackShape(
            side: BorderSide(color: scheme.irisLineSurface, width: 1),
          ),
        ),
        child: PressRegion(
          onTap: () => showLiveStatus(context, watchLiveStatuses),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              spacing: 8,
              children: [
                NeonIcon(AppGlyphs.warning, size: 16, color: scheme.irisWarn),
                Expanded(
                  child: Text(
                    issue.pillOf(context).label,
                    style: IrisTypography.sm(
                      context,
                      emphasized: true,
                      color: scheme.irisWarn,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ExitMap extends ConsumerStatefulWidget {
  const _ExitMap({
    required this.link,
    required this.delay,
    required this.node,
    required this.embedded,
    required this.mode,
    required this.active,
    required this.paused,
    required this.available,
  });

  final int? delay;
  final String? node;
  final GlobeLink link;
  final bool embedded;
  final Mode mode;
  final bool active;
  final bool paused;
  final bool available;

  @override
  ConsumerState<_ExitMap> createState() => _ExitMapState();
}

class _ExitMapState extends ConsumerState<_ExitMap> {
  late final OutboundIpProbe _probe;

  @override
  void initState() {
    super.initState();
    _probe = ref.read(outboundIpProbeProvider.notifier);
    if (widget.node case final name?) _probe.watch(name);
  }

  @override
  void didUpdateWidget(_ExitMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.node == widget.node) return;
    if (oldWidget.node case final name?) _probe.unwatch(name);
    if (widget.node case final name?) _probe.watch(name);
  }

  @override
  void dispose() {
    if (widget.node case final name?) _probe.unwatch(name);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.node;
    final probedCode = name == null
        ? null
        : ref.watch(
            outboundIpProbeProvider.select(
              (state) => state.entryOf(name).value?.countryCode,
            ),
          );
    final upperProbed = probedCode?.toUpperCase();
    final hudText = switch ((widget.active, widget.paused, widget.mode)) {
      (false, _, _) => 'STANDBY',
      (true, true, _) => 'SUSPENDED',
      (true, false, Mode.direct) => 'DIRECT · LOCAL',
      (true, false, Mode.global) when !widget.available =>
        'GLOBAL · UNAVAILABLE',
      (true, false, _) when !widget.available => 'EXIT · UNAVAILABLE',
      _ when upperProbed != null && upperProbed.isNotEmpty =>
        'LOCAL -> ${irisDestinationLabelOf(upperProbed)}',
      _ => context.appLocalizations.noData,
    };
    if (widget.embedded) {
      return GlobeScene(
        link: widget.link,
        active: widget.active && !widget.paused,
        mode: widget.mode,
        region: upperProbed,
        hudText: widget.link == GlobeLink.normal ? hudText : null,
        surface: context.colorScheme.surface,
        delay: widget.delay,
        ink: context.colorScheme.onSurface,
      );
    }
    return IrisMap(
      embedded: widget.embedded,
      beat: name == null
          ? 0
          : ref.watch(runTimeProvider.select((time) => (time ?? 0) ~/ 1000)),
      ink: context.colorScheme.irisSlate,
      node: name,
      country: upperProbed,
      hudText: widget.link == GlobeLink.normal ? hudText : null,
    );
  }
}
