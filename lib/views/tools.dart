import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/iris_optics.dart';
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
import 'config/ntp.dart';
import 'config/on_demand.dart';
import 'config/providers.dart';
import 'config/sniffer.dart';
import 'config/tailscale.dart';
import 'config/tun.dart';
import 'config/user_agents.dart';
import 'connection/assistant.dart';
import 'connection/http_capture.dart';
import 'dashboard/globe_calibration.dart';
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
part 'tools_rows.dart';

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
    final quality = ref.watch(
      appSettingProvider.select((s) => s.irisGlobeLayout.glassQuality),
    );
    final levels = [
      (GlassQuality.smooth, l.irisGlassSmooth),
      (GlassQuality.standard, l.irisGlassStandard),
      (GlassQuality.fine, l.irisGlassFine),
    ];
    final themeLabel = themes.firstWhere((t) => t.$1 == theme).$2;
    return (
      l.taskFrequent,
      [
        if (android) ('vpn.enable', const _IrisVpnToggleRow()),
        if (desktop) ...[
          ('systemProxy', const _IrisSystemProxyToggleRow()),
          ('tun.enable', const _IrisTunToggleRow()),
        ],
        (
          'mode',
          IrisStackedSegmentedRow<Mode>(
            leading: const IrisIconWell(
              glyph: AppGlyphs.split,
              tone: IrisIconTone.secondary,
            ),
            title: l.outboundMode,
            summary: mode.label,
            value: mode,
            segments: [for (final m in Mode.values) (m, m.label)],
            onChanged: (v) => changeOutboundMode(ref, v),
          ),
        ),
        (
          'themeMode',
          IrisStackedSegmentedRow<ThemeMode>(
            leading: const IrisIconWell(glyph: AppGlyphs.sun),
            title: l.themeMode,
            summary: themeLabel,
            value: theme,
            segments: themes,
            onChanged: (v) => changeThemeMode(ref, v),
          ),
        ),
        (
          'glassQuality',
          IrisStackedSegmentedRow<GlassQuality>(
            leading: const IrisIconWell(glyph: AppGlyphs.layers),
            title: l.irisGlassQuality,
            summary: levels[quality.index].$2,
            value: quality,
            segments: levels,
            onChanged: (v) => ref
                .read(appSettingProvider.notifier)
                .update(
                  (state) => state.copyWith(
                    irisGlobeLayout: state.irisGlobeLayout.withQuality(v),
                  ),
                ),
          ),
        ),
        (
          'assistant',
          IrisListRow(
            leading: const IrisIconWell(
              glyph: AppGlyphs.sparkle,
              tone: IrisIconTone.accent,
              useNeon: true,
            ),
            title: Text(l.aiHelper),
            showChevron: true,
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

  List<_Section> _tools(bool loading, bool decryption, String theme) => [
    _captureSection(loading, decryption),
    _systemSection(theme),
    _moreSection(),
  ];

  _Section _captureSection(bool loading, bool decryption) {
    final l = context.appLocalizations;
    final capture = ref.watch(
      patchClashConfigProvider.select((s) => s.mitm.capturesHttp),
    );
    final logs = ref.watch(appSettingProvider.select((s) => s.openLogs));
    return (
      l.captureTools,
      [
        (
          'modules',
          _actionRow(
            _IrisOpenRow(
              leading: const IrisIconWell(
                glyph: AppGlyphs.eye,
                tone: IrisIconTone.secondary,
              ),
              title: Text(l.captureModules),
              subtitle: Text(
                !decryption
                    ? l.captureNeedsDecryption
                    : capture
                    ? l.httpCaptureMemoryOnly
                    : l.httpCaptureOff,
              ),
              showChevron: false,
              widget: const MitmModulesView(),
            ),
            Semantics(
              container: true,
              label: l.httpCapture,
              child: IrisDetentSwitch(
                value: capture,
                onChanged: loading || _capturing ? null : _capture,
              ),
            ),
          ),
        ),
        (
          'diagnostics',
          _IrisOpenRow(
            leading: const IrisIconWell(glyph: AppGlyphs.logs, useNeon: true),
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
    );
  }

  _Section _systemSection(String theme) {
    final l = context.appLocalizations;
    final version = globalState.installedVersion;
    final updating = ref.watch(
      appUpdateStateProvider.select((s) => s is UpdateChecking),
    );
    return (
      l.systemBackup,
      [
        (
          'appearance',
          _IrisOpenRow(
            leading: const IrisIconWell(
              glyph: AppGlyphs.paintbrush,
              useNeon: true,
            ),
            title: Text(l.appearanceLanguage),
            subtitle: Text('${Localizations.localeOf(context).label} · $theme'),
            widget: const ThemeView(includeLanguage: true),
          ),
        ),
        ('backup', const _BackupItem()),
        (
          'about',
          _actionRow(
            _IrisOpenRow(
              leading: const IrisIconWell(glyph: AppGlyphs.info, useNeon: true),
              title: Text(l.aboutUpdates),
              subtitle: Text(
                version == null ? l.loading : installedVersionLabel(version),
              ),
              showChevron: false,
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
    );
  }

  _Section _moreSection() {
    final l = context.appLocalizations;
    final developer = ref.watch(
      appSettingProvider.select((s) => s.developerMode),
    );
    return (
      l.morePreferences,
      [
        (
          'startup',
          _IrisOpenRow(
            leading: const IrisIconWell(glyph: AppGlyphs.clock),
            title: Text(l.startupAndBackground),
            widget: const _SystemSettings(),
          ),
        ),
        ('disclaimer', const _DisclaimerItem()),
        if (developer) ('developer', const _DeveloperItem()),
      ],
    );
  }

  Widget _security(bool active, bool loading) {
    final l = context.appLocalizations;
    final scheme = context.colorScheme;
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
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: IrisGlazedSheet(
          children: [
            IrisListRow(
              leading: const IrisIconWell(
                glyph: AppGlyphs.verified,
                tone: IrisIconTone.neutral,
              ),
              title: Text(l.securityTitle),
              subtitle: Text(l.loading),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IrisGlazedSheet(
            accentRailColor: _warned ? scheme.irisDanger : null,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_warned)
                    IrisListRow(
                      leading: const IrisIconWell(
                        glyph: AppGlyphs.warning,
                        tone: IrisIconTone.danger,
                      ),
                      title: Text(l.securityTitle),
                    )
                  else
                    Focus(
                      focusNode: _boundary,
                      child: _disclosureRow(
                        context,
                        leading: const IrisIconWell(
                          glyph: AppGlyphs.verified,
                          tone: IrisIconTone.neutral,
                        ),
                        title: '${l.securityTitle} · ${l.securityOff}',
                        expanded: show,
                        toggle: () => setState(() => _expanded = !show),
                      ),
                    ),
                  _foldingRows(show, [
                    locateSetting(context, 'allowLan', lanSwitch()),
                    locateSetting(
                      context,
                      'externalController',
                      controllerSwitch(),
                    ),
                    locateSetting(
                      context,
                      'mitm.enable',
                      const MitmEnableItem(),
                    ),
                  ]),
                ],
              ),
            ],
          ),
          IrisDisclosure(
            open: show,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                IrisSpace.pageX + 4,
                8,
                IrisSpace.pageX + 4,
                0,
              ),
              child: Text(
                [
                  l.lanNote,
                  l.externalControllerDesc,
                  l.mitmEnableTip,
                ].join('\n'),
                style: IrisTypography.sm(context, color: scheme.irisInk3),
              ),
            ),
          ),
        ],
      ),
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
      final anchor = ids[index];
      final highlightHeader = anchor == 'profiles';
      final Widget section;
      if (title == l.morePreferences) {
        section = Padding(
          padding: const EdgeInsets.only(top: IrisSpace.sectionTop),
          child: IrisGlazedSheet(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _disclosureRow(
                    context,
                    leading: const IrisIconWell(glyph: AppGlyphs.sliders),
                    title: title,
                    expanded: _more,
                    toggle: () => setState(() => _more = !_more),
                  ),
                  _foldingRows(_more, items),
                ],
              ),
            ],
          ),
        );
      } else {
        section = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (highlightHeader)
              locateSetting(context, anchor, IrisSectionHeader(title))
            else
              IrisSectionHeader(title),
            IrisGlazedSheet(children: items),
          ],
        );
      }
      content.add(
        highlightHeader ? section : locateSetting(context, anchor, section),
      );
    }
    final version = globalState.installedVersion;
    return IrisConfigCanvas(
      key: widget.locateOnly ? null : toolsStoreKey,
      controller: _controller,
      inset: false,
      children: [
        security,
        ...content,
        if (version != null)
          IrisPageFooter(
            leading: appDisplayName,
            trailing: installedVersionLabel(version),
          ),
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
    final security = locateSetting(
      context,
      'security',
      _security(flags.active, loading),
    );
    return Scaffold(
      backgroundColor: IrisPageGlass.of(context) ? Colors.transparent : null,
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
