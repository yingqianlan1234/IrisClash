part of 'tools.dart';

Widget _disclosureRow(
  BuildContext context, {
  required Widget leading,
  required String title,
  required bool expanded,
  required VoidCallback toggle,
}) => Semantics(
  expanded: expanded,
  child: IrisListRow(
    leading: leading,
    title: Text(title),
    trailing: AnimatedRotation(
      turns: expanded ? .25 : 0,
      duration: context.motionDuration(
        Duration(milliseconds: expanded ? 240 : 180),
      ),
      curve: IrisMotion.enter,
      child: GlyphIcon(
        AppGlyphs.chevronForward,
        size: 16,
        color: context.colorScheme.irisInk3.withValues(alpha: 0.72),
      ),
    ),
    onTap: toggle,
  ),
);

Widget _actionRow(Widget row, Widget action) => Row(
  children: [
    Expanded(child: row),
    ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 144),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(end: 12),
        child: action,
      ),
    ),
  ],
);

class _IrisVpnToggleRow extends ConsumerWidget {
  const _IrisVpnToggleRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(vpnSettingProvider.select((s) => s.enable));
    void toggle(bool value) => ref
        .read(vpnSettingProvider.notifier)
        .update((state) => state.copyWith(enable: value));
    return IrisListRow(
      leading: IrisApertureMark(active: enabled),
      title: const Text('VPN'),
      trailing: IrisDetentSwitch(
        value: enabled,
        semanticLabel: 'VPN',
        onChanged: toggle,
      ),
      onTap: () => toggle(!enabled),
    );
  }
}

class _IrisTunToggleRow extends ConsumerWidget {
  const _IrisTunToggleRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final label = context.appLocalizations.tun;
    final enabled = ref.watch(
      patchClashConfigProvider.select((s) => s.tun.enable),
    );
    void toggle(bool value) =>
        ref.read(setupActionProvider.notifier).setTun(value);
    return IrisListRow(
      leading: IrisApertureMark(active: enabled),
      title: Text(label),
      trailing: IrisDetentSwitch(
        value: enabled,
        semanticLabel: label,
        onChanged: toggle,
      ),
      onTap: () => toggle(!enabled),
    );
  }
}

class _IrisSystemProxyToggleRow extends ConsumerWidget {
  const _IrisSystemProxyToggleRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final label = context.appLocalizations.systemProxy;
    final enabled = ref.watch(
      networkSettingProvider.select((s) => s.systemProxy),
    );
    void toggle(bool value) => ref
        .read(networkSettingProvider.notifier)
        .update((state) => state.copyWith(systemProxy: value));
    return IrisListRow(
      leading: const IrisIconWell(
        glyph: AppGlyphs.computer,
        tone: IrisIconTone.secondary,
      ),
      title: Text(label),
      trailing: IrisDetentSwitch(
        value: enabled,
        semanticLabel: label,
        onChanged: toggle,
      ),
      onTap: () => toggle(!enabled),
    );
  }
}

class _IrisOpenRow extends StatelessWidget {
  const _IrisOpenRow({
    required this.leading,
    required this.title,
    this.subtitle,
    this.trailingValue,
    this.showChevron = true,
    this.widget,
    this.builder,
    this.forceFull = true,
  }) : assert((widget == null) != (builder == null));

  final Widget leading;
  final Widget title;
  final Widget? subtitle;
  final String? trailingValue;
  final bool showChevron;
  final Widget? widget;
  final WidgetBuilder? builder;
  final bool forceFull;

  Widget _buildPage(BuildContext context) => widget ?? builder!(context);

  @override
  Widget build(BuildContext context) {
    if (!context.isMobileView) {
      return IrisListRow(
        leading: leading,
        title: title,
        subtitle: subtitle,
        trailingValue: trailingValue,
        showChevron: showChevron,
        onTap: () => showNestedExtend<void>(
          context,
          props: ExtendProps(forceFull: forceFull),
          builder: _buildPage,
        ),
      );
    }
    return OpenContainer<void>(
      clipBehavior: Clip.none,
      closedBuilder: (context, action) => IrisListRow(
        leading: leading,
        title: title,
        subtitle: subtitle,
        trailingValue: trailingValue,
        showChevron: showChevron,
        onTap: action,
      ),
      openBuilder: (context, _) => _buildPage(context),
    );
  }
}

Widget _navigationItem(
  BuildContext context,
  WidgetRef ref,
  NavigationItem navigationItem,
) {
  final profile = navigationItem.label == PageLabel.profiles
      ? ref.watch(
          currentProfileProvider.select((profile) => profile?.realLabel),
        )
      : null;
  return _IrisOpenRow(
    leading: IrisIconWell(glyph: navigationItem.glyph, useNeon: true),
    title: Text(navigationItem.label.label),
    subtitle: profile != null
        ? Text(profile, maxLines: 1, overflow: TextOverflow.ellipsis)
        : navigationItem.label == PageLabel.resources
        ? Text(context.appLocalizations.formerResources)
        : Text(context.appLocalizations.nullProfileDesc),
    builder: navigationItem.label == PageLabel.resources
        ? (_) => const RuleManagementView()
        : navigationItem.builder,
    forceFull: navigationItem.modes.contains(NavigationItemMode.moreFull),
  );
}

class _SystemSettings extends StatelessWidget {
  const _SystemSettings();

  @override
  Widget build(BuildContext context) {
    final strings = context.appLocalizations;
    return BaseScaffold(
      title: strings.startupAndBackground,
      body: IrisConfigCanvas(
        children: [
          generateGroup(
            locatedRows(
              context,
              [
                'autoLaunch',
                if (system.isDesktop) 'silentLaunch',
                'minimizeOnExit',
                if (system.isAndroid) ...[
                  'hidden',
                  'showNotificationStopAction',
                ],
              ],
              [...launchItems(), ...backgroundItems()],
            ),
          ),
          if (system.isMacOS)
            generateSection(
              title: strings.system,
              items: locatedRows(context, const [
                'showTrayTitle',
                'monochromeTrayIcon',
              ], trayItems()),
            ),
        ],
      ),
    );
  }
}

class _BackupItem extends StatelessWidget {
  const _BackupItem();

  @override
  Widget build(BuildContext context) {
    return _IrisOpenRow(
      leading: const IrisIconWell(glyph: AppGlyphs.backupRestore),
      title: Text(context.appLocalizations.backupAndRestore),
      widget: const BackupAndRestore(),
    );
  }
}

class _AccessItem extends ConsumerWidget {
  const _AccessItem();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = context.appLocalizations;
    final access = ref.watch(
      vpnSettingProvider.select((state) => state.accessControlProps),
    );
    final mode = access.mode == AccessControlMode.acceptSelected
        ? strings.whitelistMode
        : strings.blacklistMode;
    final status = access.enable
        ? '$mode · ${access.currentList.length}'
        : strings.accessControlDisabledDesc;
    return _IrisOpenRow(
      leading: const IrisIconWell(glyph: AppGlyphs.appsList),
      title: Text(context.appLocalizations.accessControl),
      subtitle: Text(strings.formerAccessControl),
      trailingValue: status,
      widget: const AccessView(),
    );
  }
}

class _NetworkItem extends StatelessWidget {
  const _NetworkItem({required this.overrides});
  final int overrides;

  @override
  Widget build(BuildContext context) {
    final title = context.appLocalizations.networkAndCore;
    return _IrisOpenRow(
      leading: const IrisIconWell(glyph: AppGlyphs.key),
      title: Text(title),
      subtitle: overrides == 0
          ? null
          : Text('${context.appLocalizations.overrideEntries} · $overrides'),
      widget: const GeneralView(expandCore: false),
    );
  }
}

class _DnsItem extends ConsumerWidget {
  const _DnsItem({required this.overrides});
  final int overrides;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final custom = ref.watch(
      currentProfileProvider.select((p) => p?.type == ProfileType.custom),
    );
    return _IrisOpenRow(
      leading: const IrisIconWell(glyph: AppGlyphs.dns),
      title: Text(l.globalDnsTitle),
      subtitle: Text(
        [
          '${l.overrideEntries} · $overrides',
          if (custom) l.customDnsNotice,
          l.dnsOverrideDesc,
        ].join('\n'),
      ),
      widget: const DnsView(),
    );
  }
}

class _DisclaimerItem extends StatelessWidget {
  const _DisclaimerItem();

  @override
  Widget build(BuildContext context) {
    return _IrisOpenRow(
      leading: const IrisIconWell(glyph: AppGlyphs.gavel),
      title: Text(context.appLocalizations.disclaimer),
      widget: const DisclaimerView(),
    );
  }
}

class _DeveloperItem extends StatelessWidget {
  const _DeveloperItem();

  @override
  Widget build(BuildContext context) {
    return _IrisOpenRow(
      leading: const IrisIconWell(glyph: AppGlyphs.cpu, useNeon: true),
      title: Text(context.appLocalizations.developerOptions),
      widget: const DeveloperView(),
    );
  }
}

Widget _foldingRows(bool open, List<Widget> rows) => IrisDisclosure(
  open: open,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final row in rows) ...[const IrisSheetDivider(), row],
    ],
  ),
);
