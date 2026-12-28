part of 'tools.dart';

class _SettingsResults extends ConsumerStatefulWidget {
  const _SettingsResults({
    required this.query,
    required this.platform,
    required this.security,
  });

  final String query;
  final TargetPlatform? platform;
  final Widget security;

  @override
  ConsumerState<_SettingsResults> createState() => _SettingsResultsState();
}

class _SettingsResultsState extends ConsumerState<_SettingsResults> {
  int _sequence = 0;
  bool _opening = false;
  SearchAccess? _previous;
  Locale? _locale;
  List<SettingsTarget> _targets = [];
  List<SettingsTarget> _results = [];
  String? _query;
  late final ScrollController _controller;

  @override
  void initState() {
    super.initState();
    _controller = sheetScrollController(context);
  }

  SearchAccess _access({required bool watch}) {
    T read<T>(ProviderListenable<T> provider) =>
        watch ? ref.watch(provider) : ref.read(provider);
    final developer = read(appSettingProvider.select((s) => s.developerMode));
    return (
      platform:
          widget.platform ??
          (system.isLinux
              ? TargetPlatform.linux
              : system.isWindows
              ? TargetPlatform.windows
              : system.isMacOS
              ? TargetPlatform.macOS
              : defaultTargetPlatform),
      developer: developer,
      crash: developer && globalState.canCrashCore,
      download: developer && selfUpdateAsset != null,
      tv: system.isTV,
      textScale: read(themeSettingProvider.select((s) => s.textScale.enable)),
      appAccess: read(
        vpnSettingProvider.select((s) => s.accessControlProps.enable),
      ),
      ipv6: read(vpnSettingProvider.select((s) => s.ipv6)),
      traffic: read(appSettingProvider.select((s) => s.trafficStatistics)),
      geo: read(patchClashConfigProvider.select((s) => s.geoAutoUpdate)),
      decryption: read(patchClashConfigProvider.select((s) => s.mitm.enable)),
      dav: read(davSettingProvider.select((s) => s != null)),
      tailnet: read(tailnetLiveProvider),
      congestion: congestionControllers.any(read(tunCongestionAvailable)),
      authentication: read(
        networkSettingProvider.select((s) => s.authentication.enable),
      ),
      pac: read(networkSettingProvider.select((s) => s.pacMode)),
      controller: read(
        patchClashConfigProvider.select(
          (s) => s.externalController == ExternalControllerStatus.open,
        ),
      ),
      customInterface: read(
        patchClashConfigProvider.select(
          (s) => s.interfaceNameMode == InterfaceNameMode.custom,
        ),
      ),
    );
  }

  @override
  void didUpdateWidget(_SettingsResults oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.query != oldWidget.query) {
      _sequence++;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _controller.hasClients) {
          _controller.jumpTo(0);
        }
      });
    }
  }

  @override
  void dispose() {
    _sequence++;
    _controller.dispose();
    super.dispose();
  }

  Future<void> _open(SettingsTarget target) async {
    if (!mounted ||
        _opening ||
        _access(watch: false) != _previous ||
        _locale != Localizations.localeOf(context) ||
        !_results.contains(target)) {
      return;
    }
    _opening = true;
    final serial = ++_sequence;
    final request = SettingsRequest(
      target.anchor,
      target.label,
      () => mounted && serial == _sequence,
      expand: target.expand,
      field: target.field,
      object: switch (target.page) {
        SettingsPage.icons => !const {'icons', 'import'}.contains(target.field),
        SettingsPage.module || SettingsPage.dialers => true,
        SettingsPage.providers ||
        SettingsPage.ruleProviders => target.field != 'providers',
        SettingsPage.proxy => target.field != 'proxy',
        SettingsPage.filters => target.field != 'filters',
        SettingsPage.groups => !const {'groups', 'sort'}.contains(target.field),
        SettingsPage.scripts => target.field != 'scripts',
        SettingsPage.rules => !const {
          'rules',
          'list',
          'add',
          'sort',
          'selectAll',
        }.contains(target.field),
        SettingsPage.profileRules => !const {
          'list',
          'add',
          'sort',
          'selectAll',
        }.contains(target.field),
        _ => false,
      },
      seek: !const {
        'networkAndCore',
        'onDemand',
        'tailscale',
        'options',
        'backup',
        'startup',
        'hotkeys',
        'profile',
        'proxy',
        'yaml',
        'save',
        'extend',
        'ntpOverrideKeys',
        'snifferOverrideKeys',
      }.contains(target.field),
    );
    FocusScope.of(context).unfocus();
    try {
      if (target.page == SettingsPage.ports) {
        await showPortSettings(context, request);
      } else if (target.page == SettingsPage.assistant) {
        await BaseNavigator.pushOverSheet<void>(
          context,
          request.wrap(const ConnectionAssistant()),
        );
      } else {
        await pushNestedPage<void>(
          context,
          request.wrap(_page(target, request)),
        );
      }
    } finally {
      _opening = false;
      if (serial == _sequence) {
        _sequence++;
      }
    }
  }

  Widget _page(SettingsTarget t, SettingsRequest request) => switch (t.page) {
    SettingsPage.home => ToolsView(platform: widget.platform, locateOnly: true),
    SettingsPage.assistant => const ConnectionAssistant(),
    SettingsPage.network => const GeneralView(expandCore: false),
    SettingsPage.core =>
      t.field == 'userAgents' ? const UserAgentsView() : const GeneralView(),
    SettingsPage.demand => const OnDemandView(),
    SettingsPage.tailscale => const TailscaleView(),
    SettingsPage.access => const AccessView(),
    SettingsPage.dns => const DnsView(),
    SettingsPage.profiles => const ProfilesView(),
    SettingsPage.rules => const RuleManagementView(),
    SettingsPage.scripts => const RuleManagementView(
      initialTab: RuleTab.scripts,
    ),
    SettingsPage.resources => const RuleManagementView(showResources: true),
    SettingsPage.proxy => const CustomProxiesView(),
    SettingsPage.ruleProviders => const ClashProvidersView(),
    SettingsPage.filters => const FiltersView(),
    SettingsPage.icons => const IconSetsView(),
    SettingsPage.capture || SettingsPage.module => const MitmModulesView(),
    SettingsPage.options => const MitmOptionsView(),
    SettingsPage.logs => const DiagnosticsView(),
    SettingsPage.queries => const DiagnosticsView(
      initialTab: DiagnosticTab.dns,
    ),
    SettingsPage.status => DiagnosticsView(
      initialTab: DiagnosticTab.status,
      panel: switch (t.field) {
        'memory' => DiagnosticPanel.memory,
        'service' => DiagnosticPanel.service,
        _ => null,
      },
    ),
    SettingsPage.appearance => const ThemeView(includeLanguage: true),
    SettingsPage.hotkeys => const HotKeyView(),
    SettingsPage.backup => const BackupAndRestore(),
    SettingsPage.about => const AboutView(),
    SettingsPage.startup => const _SystemSettings(),
    SettingsPage.disclaimer => const DisclaimerView(),
    SettingsPage.developer => Consumer(
      builder: (context, ref, _) =>
          ref.watch(appSettingProvider.select((s) => s.developerMode))
          ? const DeveloperView()
          : Center(child: Text(context.appLocalizations.searchUnavailable)),
    ),
    SettingsPage.ports => throw StateError(t.id),
    _ => _profilePicker(t, request),
  };

  Widget _profilePicker(SettingsTarget t, SettingsRequest request) {
    bool accepts(Profile p) => switch (t.page) {
      SettingsPage.edit =>
        const {
              'url',
              'trustInbounds',
              'autoUpdate',
              'autoUpdateDuration',
            }.contains(t.field)
            ? p.type == ProfileType.url
            : p.type != ProfileType.custom,
      SettingsPage.extend => p.type != ProfileType.custom,
      _ => p.type == ProfileType.custom,
    };
    return ProfilesView(
      picker: true,
      accepts: accepts,
      onPick: (context, id) {
        final profile = ref.read(profileProvider(id));
        if (profile == null || !accepts(profile) || !request.active(context)) {
          dialogs.showBanner(context.appLocalizations.searchUnavailable);
          return;
        }
        final next = request.next();
        if (t.page == SettingsPage.edit) {
          unawaited(showEditProfile(context, profile, location: next));
          return;
        }
        final child = switch (t.page) {
          SettingsPage.profileDns => DnsView.profile(id),
          SettingsPage.providers => CustomProvidersView(id),
          SettingsPage.profileRules => CustomRulesView(id),
          SettingsPage.dialers => CustomProxyDialersView(id),
          SettingsPage.ntp => NtpView(id),
          SettingsPage.sniffer => SnifferView(id),
          SettingsPage.profileTun => TunView(id),
          _ => null,
        };
        final view = t.page == SettingsPage.extend
            ? ExtendView(profileId: id)
            : CustomProfileView(
                profileId: id,
                destination: child == null
                    ? null
                    : next.wrap(_guardedProfile(id, accepts, child)),
              );
        unawaited(
          pushNestedPage<void>(
            context,
            request.next().wrap(_guardedProfile(id, accepts, view)),
          ),
        );
      },
    );
  }

  Widget _guardedProfile(
    int id,
    bool Function(Profile profile) accepts,
    Widget child,
  ) {
    return Consumer(
      builder: (context, ref, _) {
        final live = ref.watch(profileProvider(id));
        if (live == null || !accepts(live)) {
          return Center(
            child: Text(context.appLocalizations.searchUnavailable),
          );
        }
        return child;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final locale = Localizations.localeOf(context);
    final access = _access(watch: true);
    if (_locale != locale || _previous != access) {
      _targets = settingsTargets(l, access);
      _locale = locale;
      _previous = access;
      _query = null;
    }
    if (_query != widget.query) {
      _query = widget.query;
      _results = searchSettings(_targets, widget.query);
    }
    return IrisConfigCanvas(
      controller: _controller,
      inset: false,
      children: [
        widget.security,
        if (_results.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: IrisSpace.sectionTop),
            child: Center(
              child: Text(
                l.noSearchResults,
                style: IrisTypography.sm(
                  context,
                  color: context.colorScheme.irisInk3,
                ),
              ),
            ),
          ),
      ],
      extraCount: _results.length,
      extraBuilder: (context, index) {
        final t = _results[index];
        final icon = switch (t.id) {
          'core.core' => AppGlyphs.settings,
          'capture.capture' => AppGlyphs.eye,
          'logs.diagnostics' => AppGlyphs.logs,
          'status.service' => AppGlyphs.signal,
          'status.memory' => AppGlyphs.memory,
          'queries.dns' => AppGlyphs.connections,
          _ => null,
        };
        return KeyedSubtree(
          key: ValueKey(t.id),
          child: Padding(
            padding: EdgeInsets.only(top: index == 0 ? 12 : 8),
            child: IrisGlazedSheet(
              indentedDividers: icon != null,
              children: [
                IrisListRow(
                  leading: icon == null
                      ? null
                      : IrisIconWell(glyph: icon, useNeon: true),
                  title: Text(t.label),
                  subtitle: Text(
                    [
                      t.path,
                      if (t.condition != null)
                        '${l.searchRequires} · ${t.condition}',
                    ].join('\n'),
                  ),
                  showChevron: true,
                  onTap: () => _open(t),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
