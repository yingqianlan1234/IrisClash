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
    return PressRegion(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          spacing: 12,
          children: [
            IrisIconWell(
              glyph: isDirect || delay == null || delay! <= 0
                  ? AppGlyphs.proxies
                  : AppGlyphs.signal,
              tone: isDirect ? IrisIconTone.secondary : IrisIconTone.accent,
              useNeon: true,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  if (GlobeScope.of(context)?.layout.level('exit') != 'compact')
                    IrisNameText(
                      groupTitle,
                      resolved: groupLabel,
                      showBadge: false,
                      style: DashboardText.label(context),
                    ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: IrisNameText(
                      exit,
                      resolved: exitLabel,
                      style: AppTextStyle.headline
                          .of(context, emphasized: true)
                          .copyWith(color: scheme.onSurface),
                    ),
                  ),
                ],
              ),
            ),
            if (!isDirect)
              Text(
                delay == null || delay == 0
                    ? '—'
                    : delay! < 0
                    ? delayFailureText(delay!, strings)
                    : '$delay ms',
                style: AppTextStyle.caption1
                    .of(context, emphasized: scheme.isFastOrErrorDelay(delay))
                    .toTabular
                    .copyWith(
                      color: scheme.delayColor(delay) ?? scheme.irisInk3,
                    ),
              ),
          ],
        ),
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
        final roomy = !compact && box.maxHeight >= 90;
        final summary = Text(
          strings.nodesSummary(groupCount, nodeCount),
          style: DashboardText.label(context).toTabular,
        );
        return Padding(
          padding: EdgeInsets.symmetric(
            horizontal: scope?.change == null ? 12 : 0,
          ),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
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
                              style: AppTextStyle.callout
                                  .of(context, emphasized: true)
                                  .copyWith(color: scheme.onSurface),
                            ),
                          ),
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
                      if (!compact && profile != null && (!hasQuota || roomy))
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: summary,
                          ),
                        ),
                      if (!compact && hasQuota)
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
                      if (roomy && profile != null)
                        Flexible(
                          child: Text(
                            [
                              if (!hasQuota) strings.unknown,
                              if (quota?.expireDate case final date?)
                                date.toIso8601String().split('T').first,
                            ].join(' · '),
                            maxLines: 1,
                            style: DashboardText.label(context),
                          ),
                        ),
                    ],
                  ),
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
        child: DecoratedBox(
          decoration: const BoxDecoration(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
  late final _controller = sheetScrollController(context);

  @override
  void dispose() {
    _controller.dispose();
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
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => LinearGradient(
        colors: [
          editing ? const Color(0xffffffff) : const Color(0x00000000),
          const Color(0xffffffff),
          const Color(0xffffffff),
          const Color(0x00000000),
        ],
        stops: const [0, .07, .88, 1],
      ).createShader(bounds),
      child: PrismListView(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        padding: editing
            ? EdgeInsets.zero
            : const EdgeInsets.symmetric(horizontal: 18),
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
        child: Padding(
          padding: limb
              ? EdgeInsets.zero
              : const EdgeInsets.symmetric(horizontal: 40),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: _StatusMetaBar(active: active, paused: paused, mode: mode),
          ),
        ),
      ),
      GlobeArrival(
        GlobeBeat.status,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            status,
            style: AppTextStyle.custom(
              context,
              size: titleSize,
              leading: titleSize * 1.12,
              weight: AppTextStyle.title1.emphasizedWeight,
            ).copyWith(color: context.colorScheme.onSurface),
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
    final dotColor = active && !paused ? scheme.irisAccent : scheme.irisInk3;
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
              Text(
                getTimeText(runTime),
                style: AppTextStyle.caption1
                    .of(context, emphasized: active)
                    .toTabular
                    .copyWith(color: scheme.irisInk3),
              ),
              Text('·', style: DashboardText.label(context)),
              Text(mode.label, style: DashboardText.label(context)),
              if (takeoverParts.isNotEmpty) ...[
                Text('·', style: DashboardText.label(context)),
                Text(
                  takeoverParts.join(' + '),
                  style: DashboardText.label(context).toTabular,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
