import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/api/errors.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/form/form.dart';
import 'package:fl_clash/models/clash_config.dart';
import 'package:fl_clash/models/profile.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

bool _runsScript(Profile? profile) =>
    profile?.type != ProfileType.custom && profile?.scriptId != null;

/// A custom profile has no profile file: its own groups, the app proxies they
/// name and its own rules stand in.
ClashConfig? watchProfileOutbounds(WidgetRef ref, int profileId) {
  if (ref.watch(
    profileProvider(
      profileId,
    ).select((state) => state?.type == ProfileType.custom),
  )) {
    final data = ref.watch(customProfileDataProvider(profileId));
    final proxies = ref.watch(customProxiesProvider).value;
    final rules = ref.watch(profileRulesProvider(profileId)).value;
    if (data == null || proxies == null || rules == null) {
      return null;
    }
    return ClashConfig(
      proxyGroups: data.proxyGroups,
      rules: rules,
      proxies: [
        for (final proxy in proxies)
          if (proxy.definition case {
            'name': final String name,
            'type': final String type,
          } when data.namedProxies.contains(name))
            Proxy(name: name, type: type),
      ],
    );
  }
  return ref.watch(clashConfigProvider(profileId)).value;
}

String? _watchFallback(WidgetRef ref, int profileId) =>
    ref.watch(
      profileProvider(
        profileId,
      ).select((state) => state?.type == ProfileType.custom),
    )
    ? matchTargetOf(watchProfileOutbounds(ref, profileId)?.rules ?? const [])
    : ref.watch(profileMatchTargetProvider(profileId)).value;

Set<String> outboundNamesOf(ClashConfig config) => {
  for (final item in config.proxyGroups) item.name,
  for (final item in config.proxies) item.name,
};

class ProfileOutboundSheet extends ConsumerWidget {
  final int profileId;
  final String title;
  final OutboundPick? Function(WidgetRef ref) selectedOf;

  /// The exit being mapped, whose default then leads the sheet.
  final String? exit;
  final Iterable<String> exits;

  const ProfileOutboundSheet({
    super.key,
    required this.profileId,
    required this.title,
    required this.selectedOf,
    this.exit,
    this.exits = const [],
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final exit = this.exit;
    const defaultPick = (name: '', exit: false);
    final outbounds = ref.watch(profileProvider(profileId).select(_runsScript))
        ? ref.watch(clashConfigProvider(profileId))
        : const AsyncData(ClashConfig());
    if (outbounds case AsyncError(:final error)) {
      return Scaffold(
        title: title,
        body: NullStatus(
          label: appLocalizations.scriptFailed,
          description: switch (error) {
            CoreMethodException(:final rejection) => rejection,
            _ => '$error',
          },
          illustration: NullStatusIllustration.error,
          action: exit == null
              ? null
              : TonalButton(
                  size: TonalButtonSize.bar,
                  label: appLocalizations.exitDefault,
                  onPressed: () => Navigator.of(context).pop(defaultPick),
                ),
        ),
      );
    }
    final clashConfig = watchProfileOutbounds(ref, profileId);
    final fallback = _watchFallback(ref, profileId);
    final groups = clashConfig?.proxyGroups ?? const [];
    final proxies = clashConfig?.proxies ?? const [];
    final groupTypes = {for (final item in groups) item.name: item.type.name};
    final proxyTypes = {for (final item in proxies) item.name: item.type};
    OutboundPick outbound(String name) => (name: name, exit: false);
    return SelectionSheet<OutboundPick>(
      title: title,
      sections: [
        if (exit != null)
          SelectionSection(
            items: const [defaultPick],
            subtitleBuilder: (_, _) =>
                groupTypes.containsKey(exit) || proxyTypes.containsKey(exit)
                ? exit
                : fallback,
          ),
        SelectionSection(
          label: appLocalizations.basicStrategy,
          items: [
            for (final name in RuleTarget.ruleTargetNames)
              if (!groupTypes.containsKey(name)) outbound(name),
            ...ref.watch(meshOutboundsProvider).map(outbound),
          ],
        ),
        SelectionSection(
          label: appLocalizations.ruleTarget,
          items: groupTypes.keys.map(outbound).toList(),
          subtitleBuilder: (_, item) => groupTypes[item.name] ?? '',
        ),
        SelectionSection(
          label: appLocalizations.proxies,
          items: proxyTypes.keys.map(outbound).toList(),
          subtitleBuilder: (_, item) => proxyTypes[item.name] ?? '',
        ),
        if (exits.isNotEmpty)
          SelectionSection(
            label: appLocalizations.existingExits,
            items: [for (final name in exits) (name: name, exit: true)],
          ),
      ],
      labelBuilder: (item) =>
          item.name.isEmpty ? appLocalizations.exitDefault : item.name,
      selectedOf: selectedOf,
      onSelected: (item) => Navigator.of(context).pop(item),
      loadingStatus: outbounds is AsyncLoading
          ? const NullStatus(illustration: NullStatusIllustration.proxies)
          : null,
    );
  }
}

class ExitsSection extends ConsumerWidget {
  final int? profileId;
  final Set<String>? policies;

  const ExitsSection(int this.profileId, {super.key}) : policies = null;

  const ExitsSection.module(
    this.profileId, {
    super.key,
    required Set<String> this.policies,
  });

  List<String> _watchExits(WidgetRef ref) {
    if (policies case final policies?) {
      return policies.toList();
    }
    final profileId = this.profileId!;
    final own = ref.watch(profileRulesProvider(profileId)).value ?? const [];
    final global = ref.watch(globalRulesProvider).value ?? const [];
    final disabled =
        (ref.watch(profileDisabledRuleIdsProvider(profileId)).value ??
                const <int>[])
            .toSet();
    return customExitsOf([
      ...own,
      ...global.where((rule) => !disabled.contains(rule.id)),
    ]).toList();
  }

  Future<void> _handleSelect(
    BuildContext context,
    WidgetRef ref,
    int profileId,
    String exit,
  ) async {
    final pick = await showNestedSheet<OutboundPick>(
      context,
      builder: (_) => ProfileOutboundSheet(
        profileId: profileId,
        title: exit,
        exit: exit,
        selectedOf: (ref) => (
          name: ref.watch(
            profileProvider(
              profileId,
            ).select((state) => state?.exitTargets[exit] ?? ''),
          ),
          exit: false,
        ),
      ),
    );
    final res = pick?.name;
    if (res == null || !context.mounted) {
      return;
    }
    ref.read(profilesProvider.notifier).updateProfile(profileId, (state) {
      final exitTargets = {...state.exitTargets}..remove(exit);
      return state.copyWith(
        exitTargets: res.isEmpty ? exitTargets : {...exitTargets, exit: res},
      );
    });
    // The added rules page has its own apply button; a module's page has none.
    if (policies != null) {
      ref
          .read(setupActionProvider.notifier)
          .applyProfileDebounce(silence: true);
    }
  }

  Widget _buildExit(
    BuildContext context,
    WidgetRef ref, {
    required int? profileId,
    required String exit,
    required String? target,
    required Set<String>? names,
    required String? fallback,
  }) {
    bool usable(String? name) =>
        name != null &&
        outboundDefined(
          name,
          defined: names!,
          mesh: ref.watch(meshOutboundsProvider),
        );
    final invalid = names != null && target != null && !usable(target);
    final value = target ?? context.appLocalizations.exitDefault;
    final onTap = profileId == null
        ? null
        : () {
            _handleSelect(context, ref, profileId, exit);
          };
    if (policies != null) {
      final row = ListItem(
        title: Text(exit),
        onTap: onTap,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: TooltipLabel(
                value,
                style: context.listValueStyle.copyWith(
                  color: invalid ? context.colorScheme.error : null,
                ),
                maxLines: 1,
              ),
            ),
            const GlyphIcon(AppGlyphs.chevronForward),
          ],
        ),
      );
      return profileId == null ? Opacity(opacity: 0.38, child: row) : row;
    }
    final actual = names == null || target != null
        ? null
        : names.contains(exit)
        ? exit
        : usable(fallback)
        ? fallback
        : null;
    return ListItem(
      title: Text(exit),
      subtitle: actual == null ? null : Text(actual),
      trailing: Text(
        value,
        style: AppTextStyle.subheadline
            .of(context)
            .toJetBrainsMono
            .copyWith(
              color: invalid
                  ? context.colorScheme.error
                  : context.colorScheme.tertiary,
            ),
      ),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exits = _watchExits(ref);
    if (exits.isEmpty) {
      return const SizedBox.shrink();
    }
    final appLocalizations = context.appLocalizations;
    final profileId = this.profileId;
    final profile = profileId == null
        ? null
        : ref.watch(profileProvider(profileId));
    final outbounds = profileId == null
        ? null
        : watchProfileOutbounds(ref, profileId);
    final names = outbounds == null ? null : outboundNamesOf(outbounds);
    final fallback = profileId == null ? null : _watchFallback(ref, profileId);
    return generateSection(
      title: appLocalizations.outboundExit,
      footer: policies == null
          ? null
          : profile == null
          ? appLocalizations.tailnetProxyNoProfile
          : appLocalizations.mitmExitProfileNote(profile.realLabel),
      items: [
        for (final exit in exits)
          _buildExit(
            context,
            ref,
            profileId: profileId,
            exit: exit,
            target: profile?.exitTargets[exit],
            names: names,
            fallback: fallback,
          ),
      ],
    );
  }
}
