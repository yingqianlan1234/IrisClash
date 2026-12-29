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

part 'iris_overview_group_strip.dart';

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
                      style: AppTextStyle.custom(
                        context,
                        size: 12,
                        leading: 16,
                        weight: FontWeight.w500,
                      ).copyWith(color: scheme.irisInk3),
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

  Widget _buildProfileColumn({
    required BuildContext context,
    required Profile? profile,
    required SubscriptionInfo? quota,
    required bool wide,
    required bool compact,
    required double maxWidth,
    required Widget summary,
  }) {
    final strings = context.appLocalizations;
    final scheme = context.colorScheme;
    final hasQuota = quota != null && quota.total > 0;
    return PressRegion(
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
                Text('·', style: DashboardText.label(context)),
                Flexible(
                  child: FittedBox(fit: BoxFit.scaleDown, child: summary),
                ),
              ],
              if (profile?.lastUpdateDate != null)
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth * .25),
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
            Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: summary)),
          if (!wide && !compact && hasQuota)
            Flexible(
              child: IrisQuotaRuler(
                ratio: (quota.upload + quota.download) / quota.total,
                usedLabel: dashboardTraffic(quota.upload + quota.download),
                totalLabel: dashboardTraffic(quota.total),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    watchConfigCounts();
    final profile = ref.watch(currentProfileProvider);
    final providers = ref.watch(providersProvider);
    final strings = context.appLocalizations;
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
                child: _buildProfileColumn(
                  context: context,
                  profile: profile,
                  quota: quota,
                  wide: wide,
                  compact: compact,
                  maxWidth: box.maxWidth,
                  summary: summary,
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
    final metaStyle = AppTextStyle.custom(
      context,
      size: 12,
      leading: 16,
      weight: FontWeight.w500,
    ).toTabular.copyWith(color: scheme.irisInk2);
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
