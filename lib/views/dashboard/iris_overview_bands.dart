import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'globe_arrival.dart';
import 'iris_telemetry.dart';
import 'style.dart';
import 'globe_calibration.dart';
import 'widgets/live_status.dart';
import 'widgets/profile_detail.dart';

class IrisPrimaryExitCard extends StatelessWidget {
  const IrisPrimaryExitCard({
    super.key,
    required this.isDirect,
    required this.groupTitle,
    required this.groupLabel,
    required this.exit,
    required this.exitLabel,
    required this.delay,
    required this.onTap,
  });

  final bool isDirect;
  final String groupTitle;
  final IrisLabelData? groupLabel;
  final String exit;
  final IrisLabelData? exitLabel;
  final int? delay;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strings = context.appLocalizations;
    final scheme = context.colorScheme;
    final wide = MediaQuery.sizeOf(context).width >= 840;
    return _BandAction(
      onTap: onTap,
      card: true,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: wide ? 10 : 6),
        child: Column(
          children: [
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: IrisNameText(
                      groupTitle,
                      resolved: groupLabel,
                      showBadge: false,
                      style: AppTextStyle.caption1
                          .of(context)
                          .copyWith(
                            color: scheme.irisInk3,
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                  ),
                  if (!isDirect)
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          delay == null || delay == 0
                              ? '—'
                              : delay! < 0
                              ? delayFailureText(delay!, strings)
                              : '$delay ms',
                          style: AppTextStyle.caption1
                              .of(context, emphasized: true)
                              .toTabular
                              .copyWith(color: scheme.delayColor(delay)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Row(
                spacing: 6,
                children: [
                  Expanded(child: _nodeText(context, exit, exitLabel, true)),
                  _arrow(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _arrow(BuildContext context) => Text(
  '›',
  style: AppTextStyle.custom(
    context,
    size: 14,
    leading: 16,
  ).copyWith(color: context.colorScheme.irisInk3.withValues(alpha: .65)),
);
Widget _nodeText(
  BuildContext context,
  String name,
  IrisLabelData? label,
  bool primary,
) {
  final data = label ?? parseIrisLabel(name);
  final scheme = context.colorScheme;
  return Row(
    spacing: primary ? 6 : 4,
    children: [
      for (final code in data.regions.take(2))
        Text(
          code,
          style: AppTextStyle.caption2
              .of(context, emphasized: true)
              .copyWith(color: scheme.irisInk3),
        ),
      Expanded(
        child: Text(
          data.text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyle.custom(
            context,
            size: primary ? 15 : 13,
            leading: 18,
            weight: primary ? FontWeight.w600 : FontWeight.w400,
          ).copyWith(color: primary ? scheme.irisInk1 : scheme.irisInk2),
        ),
      ),
    ],
  );
}

class _BandAction extends StatefulWidget {
  const _BandAction({
    required this.onTap,
    this.card = false,
    required this.child,
  });
  final VoidCallback onTap;
  final bool card;
  final Widget child;
  @override
  State<_BandAction> createState() => _BandActionState();
}

class _BandActionState extends State<_BandAction> {
  bool hover = false;
  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return PressRegion(
      onTap: widget.onTap,
      onHover: (value) => setState(() => hover = value),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: hover
              ? scheme.irisSurfaceHover
              : widget.card
              ? scheme.irisSurface
              : Colors.transparent,
          shape: widget.card
              ? IrisRadius.trackShape(
                  side: BorderSide(color: scheme.irisLineSurface),
                )
              : AppShape.sm,
        ),
        child: widget.child,
      ),
    );
  }
}

class IrisSubscriptionBand extends ConsumerStatefulWidget {
  const IrisSubscriptionBand({super.key, required this.groups});

  final List<Group> groups;

  @override
  ConsumerState<IrisSubscriptionBand> createState() =>
      _IrisSubscriptionBandState();
}

class _IrisSubscriptionBandState extends ConsumerState<IrisSubscriptionBand>
    with
        ConfigCountsWatch<IrisSubscriptionBand>,
        ProfileSyncFeedback<IrisSubscriptionBand> {
  int _nodeCount() => {
    for (final g in widget.groups)
      for (final p in g.all) p.name,
  }.length;

  @override
  Widget build(BuildContext context) {
    watchConfigCounts();
    final profile = ref.watch(currentProfileProvider);
    final providers = ref.watch(providersProvider);
    final strings = context.appLocalizations;
    final scheme = context.colorScheme;
    final quota = profile?.subscriptionInfo;
    final hasQuota = quota != null && quota.total > 0;
    final stats = switch (configCounts) {
      final counts? => profileStatsOf(counts, providers),
      null => null,
    };
    final groupCount = stats?.groups ?? widget.groups.length;
    final nodeCount = stats?.proxies ?? _nodeCount();
    final isSyncing =
        profile != null && ref.watch(isUpdatingProvider(profile.updatingKey));
    final retry = retryRow(profile);
    return LayoutBuilder(
      builder: (context, box) {
        final scope = GlobeScope.of(context);
        final compact = scope?.layout.level('sub') == 'compact';
        final wide = box.maxWidth >= 780 && scope?.change == null;
        final summary = Text(
          strings.nodesSummary(groupCount, nodeCount),
          style: DashboardText.label(context).toTabular,
        );
        return Padding(
          padding: EdgeInsets.symmetric(
            vertical: wide ? 12 : 0,
            horizontal: wide
                ? 16
                : scope?.change == null
                ? 12
                : 0,
          ),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                flex: wide ? 5 : 1,
                child: PressRegion(
                  onTap: () => profile == null
                      ? showProfilesSheet(context)
                      : showProfileDetailSheet(context),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        spacing: 6,
                        children: [
                          Expanded(
                            child: IrisNameText(
                              profile?.realLabel ?? strings.nullProfileDesc,
                              style: AppTextStyle.custom(
                                context,
                                size: 14,
                                leading: 18,
                                weight: FontWeight.w600,
                              ).copyWith(color: scheme.onSurface),
                            ),
                          ),
                          if (wide && !compact && profile != null) ...[
                            const Text('·'),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: summary,
                              ),
                            ),
                          ],
                          if (profile?.lastUpdateDate != null)
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: box.maxWidth * .25,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: LastUpdateTimeText(
                                  lastUpdateDate: profile?.lastUpdateDate,
                                  compact: true,
                                  style: DashboardText.label(context),
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (!wide && !compact && profile != null && !hasQuota)
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: summary,
                          ),
                        ),
                      if (!wide && !compact && hasQuota)
                        Flexible(
                          child: IrisQuotaRuler(
                            ratio:
                                (quota.upload + quota.download) / quota.total,
                            usedLabel: dashboardTraffic(
                              quota.upload + quota.download,
                            ),
                            totalLabel: dashboardTraffic(quota.total),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (wide && !compact && hasQuota)
                SizedBox(
                  width: 220,
                  child: IrisQuotaRuler(
                    ratio: (quota.upload + quota.download) / quota.total,
                    usedLabel: dashboardTraffic(quota.upload + quota.download),
                    totalLabel: dashboardTraffic(quota.total),
                  ),
                ),
              if (retry != null)
                Flexible(child: retry)
              else if (profile != null && profile.type == ProfileType.url)
                _SyncActionButton(
                  label: strings.sync,
                  syncing: isSyncing,
                  onTap: () => sync(profile),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _SyncActionButton extends StatelessWidget {
  const _SyncActionButton({
    required this.label,
    required this.syncing,
    required this.onTap,
  });

  final String label;
  final bool syncing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Semantics(
      button: true,
      enabled: !syncing,
      label: label,
      child: PressRegion(
        onTap: syncing ? null : onTap,
        child: SizedBox(
          height: 32,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                SizedBox.square(
                  dimension: 15,
                  child: IrisSwitcher(
                    duration: IrisMotion.feedback,
                    reverseDuration: IrisMotion.feedback,
                    child: syncing
                        ? const ActivityIndicator(size: 14)
                        : NeonIcon(
                            AppGlyphs.refresh,
                            size: 15,
                            color: scheme.onSurface,
                          ),
                  ),
                ),
                Text(
                  label,
                  style: AppTextStyle.caption1
                      .of(context, emphasized: true)
                      .copyWith(color: scheme.onSurface),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class IrisGroupQuickStrip extends StatefulWidget {
  const IrisGroupQuickStrip({
    super.key,
    required this.groups,
    required this.wide,
    this.limit = 5,
    required this.onOpenGroup,
    required this.onAll,
    this.labelCatalog,
  });

  final List<Group> groups;
  final bool wide;
  final int limit;
  final ValueChanged<String> onOpenGroup;
  final VoidCallback onAll;
  final IrisLabelCatalog? labelCatalog;

  @override
  State<IrisGroupQuickStrip> createState() => _IrisGroupQuickStripState();
}

class _IrisGroupQuickStripState extends State<IrisGroupQuickStrip> {
  bool _hoverAll = false;
  ScrollController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= sheetScrollController(context);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final groups = widget.groups;
    final catalog =
        widget.labelCatalog ??
        resolveIrisLabelCatalog(
          groupNames: [for (final item in groups) item.name],
          nodesByGroup: {
            for (final item in groups)
              item.name: [for (final proxy in item.all) proxy.name],
          },
        );
    final editing = GlobeScope.of(context)?.change != null;
    if (!editing) {
      final scheme = context.colorScheme;
      final strings = context.appLocalizations;
      final wide = widget.wide;
      final count = groups.length.clamp(0, widget.limit);
      final columns = wide ? 2 : 1;
      Widget line() => SizedBox(
        height: 1,
        child: ColoredBox(color: scheme.irisLineHairline),
      );
      return Padding(
        padding: wide
            ? const EdgeInsets.fromLTRB(16, 14, 16, 12)
            : const EdgeInsets.fromLTRB(14, 12, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 24,
              child: Row(
                spacing: 6,
                children: [
                  Flexible(
                    child: Text(
                      strings.proxyGroupsShort,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.footnote
                          .of(context, emphasized: true)
                          .copyWith(color: scheme.irisInk2),
                    ),
                  ),
                  Text(
                    '${groups.length}',
                    style: AppTextStyle.caption1
                        .of(context)
                        .toTabular
                        .copyWith(color: scheme.irisInk3),
                  ),
                  const Spacer(),
                  Flexible(
                    child: PressRegion(
                      onTap: widget.onAll,
                      onHover: (hover) => setState(() => _hoverAll = hover),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          groups.length > widget.limit
                              ? '${strings.connectionsAll} ${strings.proxyGroupsCount(groups.length, groups.length)} ›'
                              : '${strings.usageAllNodes} ›',
                          style: AppTextStyle.footnote
                              .of(context)
                              .toTabular
                              .copyWith(
                                fontWeight: FontWeight.w500,
                                color: _hoverAll
                                    ? scheme.irisInk1
                                    : scheme.irisInk2,
                              ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            line(),
            const SizedBox(height: 4),
            if (count == 0)
              Expanded(
                child: Center(
                  child: Text(
                    strings.proxyGroupsAfterStart,
                    style: DashboardText.label(context),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            for (var i = 0; i < count; i += columns) ...[
              if (i > 0)
                Row(
                  spacing: 24,
                  children: [
                    for (var j = 0; j < columns; j++) Expanded(child: line()),
                  ],
                ),
              SizedBox(
                height: 44,
                child: Row(
                  spacing: 24,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = i; j < i + columns; j++)
                      Expanded(
                        child: j >= count
                            ? const SizedBox.shrink()
                            : _GroupQuickCell(
                                group: groups[j],
                                labelCatalog: catalog,
                                onTap: () => widget.onOpenGroup(groups[j].name),
                              ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    }
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => const LinearGradient(
        colors: [
          Color(0xffffffff),
          Color(0xffffffff),
          Color(0xffffffff),
          Color(0x00000000),
        ],
        stops: [0, .07, .88, 1],
      ).createShader(bounds),
      child: PrismListView(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        itemExtent: widget.wide ? 208 : 174,
        itemCount: groups.length,
        itemBuilder: (context, index) {
          final group = groups[index];
          return _GroupQuickCell(
            group: group,
            labelCatalog: catalog,
            onTap: () => widget.onOpenGroup(group.name),
          );
        },
      ),
    );
  }
}

class _GroupQuickCell extends ConsumerWidget {
  const _GroupQuickCell({
    required this.group,
    required this.labelCatalog,
    required this.onTap,
  });

  final Group group;
  final IrisLabelCatalog labelCatalog;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = context.colorScheme;
    final strings = context.appLocalizations;
    final node = ref
        .watch(realSelectedProxyStateProvider(group.name))
        .proxyName;
    final delay = node.isEmpty
        ? null
        : ref.watch(delayProvider(proxyName: node, testUrl: group.testUrl));
    final delayText = delay == null || delay == 0
        ? '—'
        : delay < 0
        ? delayFailureText(delay, strings)
        : '$delay ms';
    if (GlobeScope.of(context)?.change == null) {
      return _BandAction(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: IrisNameText(
                  group.name,
                  resolved: labelCatalog.groupOf(group.name),
                  style: AppTextStyle.custom(
                    context,
                    size: 14,
                    leading: 18,
                    weight: FontWeight.w500,
                  ).copyWith(color: scheme.irisInk1),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 4,
                child: _nodeText(
                  context,
                  node.isEmpty ? '—' : node,
                  node.isEmpty
                      ? null
                      : labelCatalog.nodeOf(node, groupName: group.name),
                  false,
                ),
              ),
              SizedBox(
                width: 74,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  spacing: 6,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          delayText,
                          style: AppTextStyle.caption1
                              .of(context)
                              .toTabular
                              .copyWith(
                                color: scheme.delayColor(delay),
                                fontWeight: FontWeight.w500,
                              ),
                        ),
                      ),
                    ),
                    _arrow(context),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    return PressRegion(
      onTap: onTap,
      child: Padding(
        padding: GlobeScope.of(context)?.change != null
            ? EdgeInsets.zero
            : const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 1,
          children: [
            Row(
              spacing: 6,
              children: [
                Expanded(
                  child: Tooltip(
                    message: group.name,
                    child: IrisNameText(
                      group.name,
                      resolved: labelCatalog.groupOf(group.name),
                      showBadge: false,
                      style: DashboardText.label(context),
                    ),
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 52),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      delayText,
                      maxLines: 1,
                      style: AppTextStyle.caption2
                          .of(
                            context,
                            emphasized: scheme.isFastOrErrorDelay(delay),
                          )
                          .toTabular
                          .copyWith(
                            color: scheme.delayColor(delay) ?? scheme.irisInk3,
                          ),
                    ),
                  ),
                ),
              ],
            ),
            if (GlobeScope.of(context)?.layout.level('groups') != 'compact')
              IrisNameText(
                node.isEmpty ? '—' : node,
                resolved: node.isEmpty
                    ? null
                    : labelCatalog.nodeOf(node, groupName: group.name),
                style: AppTextStyle.subheadline
                    .of(context, emphasized: true)
                    .copyWith(color: scheme.onSurface),
              ),
          ],
        ),
      ),
    );
  }
}

Widget irisStatusHeading(
  BuildContext context, {
  required bool limb,
  required bool active,
  required bool paused,
  required Mode mode,
  required String status,
  required double titleSize,
}) {
  return Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: limb
        ? CrossAxisAlignment.start
        : CrossAxisAlignment.center,
    children: [
      GlobeArrival(
        GlobeBeat.status,
        child: SizedBox(
          height: limb ? 20 : 18,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: _StatusMetaBar(active: active, paused: paused, mode: mode),
          ),
        ),
      ),
      SizedBox(height: limb ? 6 : 4),
      GlobeArrival(
        GlobeBeat.status,
        child: SizedBox(
          height: limb ? 42 : 31,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              status,
              style:
                  AppTextStyle.custom(
                    context,
                    size: titleSize,
                    leading: limb ? 42 : 31,
                    weight: FontWeight.w600,
                  ).copyWith(
                    color: context.colorScheme.onSurface,
                    letterSpacing: -.8,
                  ),
            ),
          ),
        ),
      ),
    ],
  );
}

class _StatusMetaBar extends ConsumerWidget {
  const _StatusMetaBar({
    required this.active,
    required this.paused,
    required this.mode,
  });

  final bool active;
  final bool paused;
  final Mode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = context.colorScheme;
    final strings = context.appLocalizations;
    final runTime = ref.watch(runTimeProvider);
    final systemProxy = ref.watch(
      networkSettingProvider.select((state) => state.systemProxy),
    );
    final tunEnabled = ref.watch(
      patchClashConfigProvider.select((state) => state.tun.enable),
    );
    final mixedPort = ref.watch(
      patchClashConfigProvider.select((state) => state.mixedPort),
    );
    final vpnEnabled = ref.watch(
      vpnSettingProvider.select((state) => state.enable),
    );
    final takeoverParts = <String>[
      if (system.isDesktop) ...[
        if (tunEnabled) strings.tun,
        if (systemProxy) '${strings.systemProxy} :$mixedPort',
      ] else if (vpnEnabled)
        'VPN',
    ];
    final metaStyle = AppTextStyle.caption1
        .of(context)
        .toTabular
        .copyWith(color: scheme.irisInk2, fontWeight: FontWeight.w500);
    final dotColor = active && !paused ? scheme.irisStatusOk : scheme.irisInk3;
    return Semantics(
      button: true,
      label: strings.liveStatus,
      child: PressRegion(
        onTap: () => showLiveStatus(context, watchLiveStatuses),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: active && !paused ? dotColor : Colors.transparent,
                  shape: AppShape.full.copyWith(
                    side: BorderSide(color: dotColor, width: 1.5),
                  ),
                ),
                child: const SizedBox.square(dimension: 8),
              ),
              Text(getTimeText(runTime), style: metaStyle),
              Text('·', style: metaStyle),
              Text(mode.label, style: metaStyle),
              if (takeoverParts.isNotEmpty) ...[
                Text('·', style: metaStyle),
                Text(takeoverParts.join(' + '), style: metaStyle),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
