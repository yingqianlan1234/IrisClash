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
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'config/dns.dart';
import 'config/iris_config_canvas.dart';
import 'config/mitm.dart';
import 'config/mitm_modules.dart';
import 'config/network.dart';
import 'config/on_demand.dart';
import 'config/tailscale.dart';
import 'connection/assistant.dart';
import 'connection/http_capture.dart';
import 'dashboard/widgets/outbound_mode.dart';
import 'developer.dart';
import 'diagnostics.dart';
import 'disclaimer.dart';
import 'rule_management.dart';
import 'theme.dart';

class ToolsView extends ConsumerStatefulWidget {
  const ToolsView({super.key, this.platform});
  final TargetPlatform? platform;

  @override
  ConsumerState<ToolsView> createState() => _ToolViewState();
}

class _ToolViewState extends ConsumerState<ToolsView> {
  late final ScrollController _controller;
  String _query = '';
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
        if (android) ('VPN', const VPNItem()),
        if (desktop) ...[
          (l.systemProxy, const SystemProxyItem()),
          (l.tun, const TUNItem()),
        ],

        (
          l.outboundMode,
          _choice(l.outboundMode, AppGlyphs.split, mode, [
            for (final m in Mode.values) (m, m.label),
          ], (v) => changeOutboundMode(ref, v)),
        ),
        (
          l.themeMode,
          _choice(
            l.themeMode,
            AppGlyphs.sun,
            theme,
            themes,
            (v) => changeThemeMode(ref, v),
          ),
        ),
        (
          '${l.aiHelper} ${l.aiAsk}',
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
              (
                item.label == PageLabel.profiles
                    ? '${l.profileManagement} ${l.profiles} ${l.formerTaskProfiles} ${l.taskProfiles}'
                    : '${l.ruleManagement} ${l.resources} ${l.profileResources} ${l.globalAddedRules} ${l.addedRules}',
                _navigationItem(context, ref, item),
              ),
        ],
      ),
      (
        l.networkRouting,
        [
          (
            '${l.globalDnsTitle} ${l.taskCore}',
            _DnsItem(overrides: config.dns),
          ),
          if (android)
            (
              '${l.accessControl} ${l.formerAccessControl} ${l.taskNetwork}',
              const _AccessItem(),
            ),
          (
            '${l.networkAndCore} ${l.network} ${l.taskNetwork} ${l.taskCore}',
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
            '${l.captureModules} ${l.taskPrivacy}',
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
            '${l.diagnosticsTitle} ${l.taskLogs} ${l.logs}',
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
            '${l.appearanceLanguage} ${l.taskAppearance} ${l.theme} ${l.language}',
            ListItem.open(
              leading: const NeonIcon(AppGlyphs.paintbrush),
              title: Text(l.appearanceLanguage),
              subtitle: Text(
                '${Localizations.localeOf(context).label} · $theme',
              ),
              widget: const ThemeView(includeLanguage: true),
            ),
          ),
          ('${l.backupAndRestore} ${l.taskPrivacy}', const _BackupItem()),
          (
            '${l.aboutUpdates} ${l.about} ${l.checkUpdate}',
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
            l.startupAndBackground,
            ListItem.open(
              leading: const GlyphIcon(AppGlyphs.clock),
              title: Text(l.startupAndBackground),
              widget: const _SystemSettings(),
            ),
          ),
          (l.disclaimer, const _DisclaimerItem()),
          if (developer)
            (
              '${l.developerOptions} ${l.developerMode}',
              const _DeveloperItem(),
            ),
        ],
      ),
    ];
  }

  List<_Section> _search(bool desktop) {
    final l = context.appLocalizations;
    return [
      (
        l.networkAndCore,
        [
          (l.general, const _GeneralItem()),
          (l.autoRun, autoRunSwitch()),
          (l.onDemand, const OnDemandEntry()),
          (l.tailscale, const TailscaleEntry()),
        ],
      ),
      (
        l.captureModules,
        [
          (
            l.httpCapture,
            ListItem.open(
              leading: const GlyphIcon(AppGlyphs.eye),
              title: Text(l.httpCapture),
              widget: const MitmModulesView(),
            ),
          ),
          (
            'MITM ${l.mitmModules} MITM${l.mitmModules}',
            const MitmModulesItem(),
          ),
          (
            l.options,
            ListItem.open(
              title: Text(l.options),
              widget: const MitmOptionsView(),
            ),
          ),
        ],
      ),
      (
        l.diagnosticsTitle,
        [
          (
            l.logcat,
            ListItem.open(
              title: Text(l.logcat),
              widget: const DiagnosticsView(),
            ),
          ),
          (
            l.serviceStatus,
            ListItem.open(
              leading: const NeonIcon(AppGlyphs.signal),
              title: Text(l.serviceStatus),
              widget: const DiagnosticsView(
                initialTab: DiagnosticTab.status,
                panel: DiagnosticPanel.service,
              ),
            ),
          ),
          (
            l.memoryInfo,
            ListItem.open(
              leading: const GlyphIcon(AppGlyphs.memory),
              title: Text(l.memoryInfo),
              widget: const DiagnosticsView(
                initialTab: DiagnosticTab.status,
                panel: DiagnosticPanel.memory,
              ),
            ),
          ),
          (
            l.dnsQueries,
            ListItem.open(
              leading: const NeonIcon(AppGlyphs.connections),
              title: Text(l.dnsQueries),
              widget: const DiagnosticsView(initialTab: DiagnosticTab.dns),
            ),
          ),
        ],
      ),
      if (desktop)
        (
          l.appearanceLanguage,
          [('${l.shortcutTitle} ${l.hotkeyManagement}', const ShortcutItem())],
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
        if (show) ...[lanSwitch(), controllerSwitch(), const MitmEnableItem()],
      ],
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

    final controls = [l.allowLan, l.externalController, l.httpsDecryption];
    bool matches(String label) => label.toLowerCase().contains(_query);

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
        flags.decryption,
        themes.firstWhere((t) => t.$1 == theme).$2,
      ),
      if (_query.isNotEmpty) ..._search(desktop),
    ];
    final content = <Widget>[];
    for (final (title, entries) in sections) {
      final items = [
        for (final (name, row) in entries)
          if (matches(name)) row,
      ];
      if (title == l.morePreferences && _query.isEmpty) {
        content.add(
          generateGroup([
            _disclosure(title, _more, () => setState(() => _more = !_more)),
            if (_more) ...items,
          ]),
        );
      } else if (items.isNotEmpty) {
        content.add(generateSection(title: title, items: items));
      }
    }
    return Scaffold(
      title: l.settings,
      isLoading: loading,
      searchInBar: true,
      searchState: AppBarSearchState(
        onSearch: (text) {
          final query = text.trim().toLowerCase();
          if (_query == query) return;
          if (_controller.hasClients) _controller.jumpTo(0);
          setState(() {
            _query = query;
            if (!_warned && query.isNotEmpty && controls.any(matches)) {
              _expanded = true;
            }
          });
        },
      ),
      body: IrisConfigCanvas(
        key: toolsStoreKey,
        controller: _controller,
        children: [
          _security(flags.active, loading),
          ...content,
          if (content.isEmpty && !controls.any(matches))
            Center(child: Text(l.noSearchResults)),
        ],
      ),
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
          generateGroup([...launchItems(), ...backgroundItems()]),
          if (system.isMacOS)
            generateSection(title: strings.system, items: trayItems()),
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

class _GeneralItem extends StatelessWidget {
  const _GeneralItem();

  @override
  Widget build(BuildContext context) {
    return ListItem.open(
      leading: const NeonIcon(AppGlyphs.settings),
      title: Text(context.appLocalizations.general),
      widget: const GeneralView(),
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
