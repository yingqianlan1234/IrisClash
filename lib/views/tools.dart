import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/about.dart';
import 'package:fl_clash/views/access.dart';
import 'package:fl_clash/views/backup_and_restore.dart';
import 'package:fl_clash/views/config/general.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'config/dns.dart';
import 'config/filters.dart';
import 'config/icon_sets.dart';
import 'config/iris_config_canvas.dart';
import 'config/mitm.dart';
import 'config/mitm_modules.dart';
import 'config/network.dart';
import 'config/ntp.dart';
import 'config/on_demand.dart';
import 'config/providers.dart';
import 'config/sniffer.dart';
import 'config/tailscale.dart';
import 'config/tun.dart';
import 'config/user_agents.dart';
import 'connection/assistant.dart';
import 'connection/http_capture.dart';
import 'dashboard/widgets/outbound_mode.dart';
import 'developer.dart';
import 'diagnostics.dart';
import 'disclaimer.dart';
import 'hotkey.dart';
import 'profiles/custom/custom.dart';
import 'profiles/custom/custom_proxies.dart';
import 'profiles/custom/dialers.dart';
import 'profiles/custom/providers.dart';
import 'profiles/custom/rules.dart';
import 'profiles/edit.dart';
import 'profiles/extend/extend.dart';
import 'profiles/profiles.dart';
import 'rule_management.dart';
import 'settings_location.dart';
import 'settings_targets.dart';
import 'theme.dart';

part 'settings_search.dart';

class ToolsView extends ConsumerStatefulWidget {
  const ToolsView({super.key, this.platform, this.locateOnly = false});
  final TargetPlatform? platform;
  final bool locateOnly;

  @override
  ConsumerState<ToolsView> createState() => _ToolViewState();
}

class _ToolViewState extends ConsumerState<ToolsView> {
  late final ScrollController _controller;
  String _query = '';
  double _homeOffset = 0;
  final _boundary = FocusNode();
  bool _warned = false;
  bool _expanded = false;
  bool _more = false;
  bool _checking = false;
  bool _capturing = false;

  Future<void> _check() async {
    if (_checking || globalState.installedVersion == null) return;
    setState(() => _checking = true);
    try {
      await AboutView.checkUpdate(context, ref);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _capture(bool value) async {
    if (_capturing) return;
    if (ref.read(patchClashConfigProvider).mitm.enable) {
      setHttpCapture(ref, value);
      return;
    }
    setState(() => _capturing = true);
    try {
      await MitmEnableItem.setEnabled(context, ref, true, resetCapture: true);
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _controller = sheetScrollController(context);
    final request = SettingsLocation.read(context);
    if (request != null) {
      _expanded =
          request.expand.contains('security') || request.anchor == 'security';
      _more = request.expand.contains('more') || request.anchor == 'more';
    }
    if (widget.locateOnly) {
      return;
    }
    ref.listenManual(currentPageLabelProvider, (_, next) {
      if (next != PageLabel.profiles &&
          next != PageLabel.logs &&
          next != PageLabel.resources) {
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            ref.read(currentPageLabelProvider) != next ||
            ref.read(shownPageLabelProvider) != PageLabel.tools) {
          return;
        }
        final destination = ref
            .read(moreToolsSelectorStateProvider)
            .navigationItems
            .where((item) => item.label == next)
            .firstOrNull;
        if (destination == null) return;
        ref.read(currentPageLabelProvider.notifier).toPage(PageLabel.tools);
        pushNestedPage<void>(context, destination.builder(context));
      });
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _boundary.dispose();
    _controller.dispose();
    super.dispose();
  }

  _Section _quick(
    bool android,
    bool desktop,
    ThemeMode theme,
    List<(ThemeMode, String)> themes,
  ) {
    final l = context.appLocalizations;
    final mode = ref.watch(patchClashConfigProvider.select((s) => s.mode));
    return (
      l.taskFrequent,
      [
        if (android) ('vpn.enable', const VPNItem()),
        if (desktop) ...[
          ('systemProxy', const SystemProxyItem()),
          ('tun.enable', const TUNItem()),
        ],

        (
          'mode',
          _choice(l.outboundMode, AppGlyphs.split, mode, [
            for (final m in Mode.values) (m, m.label),
          ], (v) => changeOutboundMode(ref, v)),
        ),
        (
          'themeMode',
          _choice(
            l.themeMode,
            AppGlyphs.sun,
            theme,
            themes,
            (v) => changeThemeMode(ref, v),
          ),
        ),
        (
          'assistant',
          ListItem(
            leading: const NeonIcon(AppGlyphs.sparkle),
            title: Text(l.aiHelper),
            onTap: () => BaseNavigator.pushOverSheet(
              context,
              const ConnectionAssistant(),
            ),
          ),
        ),
      ],
    );
  }

  List<_Section> _network(bool android) {
    final l = context.appLocalizations;
    final nav = ref.watch(moreToolsSelectorStateProvider).navigationItems;
    final config = ref.watch(
      patchClashConfigProvider.select(
        (v) => (
          tun: v.tunOverrideKeys.length,
          dns: v.dnsOverrideKeys.length,
          general: v.generalOverrideKeys.length,
        ),
      ),
    );
    return [
      (
        l.taskProfiles,
        [
          for (final item in nav)
            if (item.label != PageLabel.logs)
              ('page.${item.label.name}', _navigationItem(context, ref, item)),
        ],
      ),
      (
        l.networkRouting,
        [
          ('dns', _DnsItem(overrides: config.dns)),
          if (android) ('access', const _AccessItem()),
          (
            'networkAndCore',
            _NetworkItem(overrides: config.tun + config.general),
          ),
        ],
      ),
    ];
  }

  List<_Section> _tools(bool loading, bool decryption, String theme) {
    final l = context.appLocalizations;
    final capture = ref.watch(
      patchClashConfigProvider.select((s) => s.mitm.capturesHttp),
    );
    final version = globalState.installedVersion;
    final updating = ref.watch(
      appUpdateStateProvider.select((s) => s is UpdateChecking),
    );
    final developer = ref.watch(
      appSettingProvider.select((s) => s.developerMode),
    );
    final logs = ref.watch(appSettingProvider.select((s) => s.openLogs));
    return [
      (
        l.captureTools,
        [
          (
            'modules',
            _actionRow(
              ListItem.open(
                leading: const GlyphIcon(AppGlyphs.eye),
                title: Text(l.captureModules),
                subtitle: Text(
                  !decryption
                      ? l.captureNeedsDecryption
                      : capture
                      ? l.httpCaptureMemoryOnly
                      : l.httpCaptureOff,
                ),
                widget: const MitmModulesView(),
              ),
              Semantics(
                container: true,
                label: l.httpCapture,
                child: Switch(
                  value: capture,
                  onChanged: loading || _capturing ? null : _capture,
                ),
              ),
            ),
          ),
          (
            'diagnostics',
            ListItem.open(
              leading: const NeonIcon(AppGlyphs.logs),
              title: Text(l.diagnosticsTitle),
              subtitle: Text('${l.logcat} · ${logs ? l.enabled : l.disabled}'),
              builder: (context) =>
                  ref
                      .read(moreToolsSelectorStateProvider)
                      .navigationItems
                      .where((i) => i.label == PageLabel.logs)
                      .firstOrNull
                      ?.builder(context) ??
                  const DiagnosticsView(),
            ),
          ),
        ],
      ),
      (
        l.systemBackup,
        [
          (
            'appearance',
            ListItem.open(
              leading: const NeonIcon(AppGlyphs.paintbrush),
              title: Text(l.appearanceLanguage),
              subtitle: Text(
                '${Localizations.localeOf(context).label} · $theme',
              ),
              widget: const ThemeView(includeLanguage: true),
            ),
          ),
          ('backup', const _BackupItem()),
          (
            'about',
            _actionRow(
              ListItem.open(
                leading: const NeonIcon(AppGlyphs.info),
                title: Text(l.aboutUpdates),
                subtitle: Text(
                  version == null ? l.loading : installedVersionLabel(version),
                ),
                widget: const AboutView(),
              ),
              TextButton(
                onPressed: _checking || updating || version == null
                    ? null
                    : _check,
                child: Text(l.checkUpdate),
              ),
            ),
          ),
        ],
      ),
      (
        l.morePreferences,
        [
          (
            'startup',
            ListItem.open(
              leading: const GlyphIcon(AppGlyphs.clock),
              title: Text(l.startupAndBackground),
              widget: const _SystemSettings(),
            ),
          ),
          ('disclaimer', const _DisclaimerItem()),
          if (developer) ('developer', const _DeveloperItem()),
        ],
      ),
    ];
  }

  Widget _security(bool active, bool loading) {
    final l = context.appLocalizations;
    final known = ref.watch(initProvider) && !loading;
    if (active) {
      _warned = true;
      _expanded = false;
    } else if (known && _warned) {
      _warned = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_warned && _boundary.context != null) {
          _boundary.requestFocus();
        }
      });
    }
    final show = _warned || known && _expanded;
    if (!known && !_warned) {
      return ListItem(title: Text(l.securityTitle), subtitle: Text(l.loading));
    }
    return generateSection(
      footer: show
          ? [l.lanNote, l.externalControllerDesc, l.mitmEnableTip].join('\n')
          : null,
      items: [
        if (_warned)
          ListItem(
            leading: GlyphIcon(
              AppGlyphs.warning,
              color: context.colorScheme.error,
            ),
            title: Text(l.securityTitle),
          )
        else
          Focus(
            focusNode: _boundary,
            child: _disclosure(
              '${l.securityTitle} · ${l.securityOff}',
              show,
              () => setState(() => _expanded = !show),
            ),
          ),
        if (show) ...[
          locateSetting(context, 'allowLan', lanSwitch()),
          locateSetting(context, 'externalController', controllerSwitch()),
          locateSetting(context, 'mitm.enable', const MitmEnableItem()),
        ],
      ],
    );
  }

  void _onSearch(String text) {
    final query = text.trim();
    if (_query == query) {
      return;
    }
    if (_query.isEmpty && _controller.hasClients) {
      _homeOffset = _controller.offset;
    }
    setState(() => _query = query);
    if (query.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _query.isEmpty && _controller.hasClients) {
          _controller.jumpTo(
            _homeOffset
                .clamp(0.0, _controller.position.maxScrollExtent)
                .toDouble(),
          );
        }
      });
    }
  }

  Widget _home(bool loading, bool decryption, Widget security) {
    final l = context.appLocalizations;
    final theme = ref.watch(themeSettingProvider.select((s) => s.themeMode));
    final themes = [
      (ThemeMode.light, l.light),
      (ThemeMode.dark, l.dark),
      (ThemeMode.system, l.auto),
    ];
    final android = widget.platform == null
        ? system.isAndroid
        : widget.platform == TargetPlatform.android;
    final desktop = widget.platform == null
        ? system.isDesktop
        : const {
            TargetPlatform.linux,
            TargetPlatform.macOS,
            TargetPlatform.windows,
          }.contains(widget.platform);
    final sections = <_Section>[
      _quick(android, desktop, theme, themes),
      ..._network(android),
      ..._tools(
        loading,
        decryption,
        themes.firstWhere((t) => t.$1 == theme).$2,
      ),
    ];
    final content = <Widget>[];
    const ids = ['quick', 'profiles', 'network', 'capture', 'system', 'more'];
    for (final (index, (title, entries)) in sections.indexed) {
      final items = [
        for (final (id, row) in entries) locateSetting(context, id, row),
      ];
      final section = title == l.morePreferences
          ? generateGroup([
              _disclosure(title, _more, () => setState(() => _more = !_more)),
              if (_more) ...items,
            ])
          : generateSection(title: title, items: items);
      content.add(locateSetting(context, ids[index], section));
    }
    return IrisConfigCanvas(
      key: widget.locateOnly ? null : toolsStoreKey,
      controller: _controller,
      children: [security, ...content],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final loading = ref.watch(loadingProvider(LoadingTag.mitm));
    final flags = ref.watch(
      patchClashConfigProvider.select(
        (v) => (
          active:
              v.allowLan ||
              v.externalController == ExternalControllerStatus.open ||
              v.mitm.enable,
          decryption: v.mitm.enable,
        ),
      ),
    );
    final security = locateSetting(
      context,
      'security',
      _security(flags.active, loading),
    );
    return Scaffold(
      title: l.settings,
      isLoading: loading,
      searchInBar: !widget.locateOnly,
      searchState: widget.locateOnly
          ? null
          : AppBarSearchState(onSearch: _onSearch),
      body: _query.isNotEmpty && !widget.locateOnly
          ? _SettingsResults(
              query: _query,
              platform: widget.platform,
              security: security,
            )
          : _home(loading, flags.decryption, security),
    );
  }
}

typedef _Section = (String, List<_Entry>);
typedef _Entry = (String, Widget);
Widget _disclosure(String title, bool expanded, VoidCallback toggle) =>
    Semantics(
      expanded: expanded,
      child: ListItem(
        title: Text(title),
        trailing: RotatedBox(
          quarterTurns: expanded ? 1 : 0,
          child: const GlyphIcon(AppGlyphs.chevronForward),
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
Widget _choice<T>(
  String title,
  Glyph glyph,
  T value,
  List<(T, String)> segments,
  ValueChanged<T> change,
) => Column(
  children: [
    ListItem(leading: NeonIcon(glyph), title: Text(title)),
    Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: SegmentedControl<T>(
        value: value,
        segments: segments,
        onChanged: change,
      ),
    ),
  ],
);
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
  return ListItem.open(
    leading: NeonIcon(navigationItem.glyph),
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
    return ListItem.open(
      leading: const GlyphIcon(AppGlyphs.backupRestore),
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
    return ListItem.open(
      leading: const GlyphIcon(AppGlyphs.appsList),
      title: Text(context.appLocalizations.accessControl),
      subtitle: Text(strings.formerAccessControl),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          Flexible(
            child: Text(status, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          const GlyphIcon(AppGlyphs.chevronForward),
        ],
      ),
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
    return ListItem.open(
      leading: const GlyphIcon(AppGlyphs.key),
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
    return ListItem.open(
      leading: const GlyphIcon(AppGlyphs.dns),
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
    return ListItem.open(
      leading: const GlyphIcon(AppGlyphs.gavel),
      title: Text(context.appLocalizations.disclaimer),
      widget: const DisclaimerView(),
    );
  }
}

class _DeveloperItem extends StatelessWidget {
  const _DeveloperItem();

  @override
  Widget build(BuildContext context) {
    return ListItem.open(
      leading: const NeonIcon(AppGlyphs.cpu),
      title: Text(context.appLocalizations.developerOptions),
      widget: const DeveloperView(),
    );
  }
}
