import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:flutter/foundation.dart';

import 'config/dns.dart';
import 'config/general.dart';
import 'config/ntp.dart';
import 'config/override.dart';
import 'config/sniffer.dart';
import 'config/tun.dart';
import 'profiles/custom/custom_proxy_fields.dart';
import 'profiles/custom/group_options.dart';

part 'settings_object_targets.dart';

enum SettingsPage {
  home,
  assistant,
  network,
  core,
  ports,
  demand,
  tailscale,
  access,
  dns,
  profiles,
  edit,
  extend,
  custom,
  groups,
  providers,
  profileRules,
  profileDns,
  dialers,
  ntp,
  sniffer,
  profileTun,
  rules,
  scripts,
  resources,
  proxy,
  ruleProviders,
  filters,
  icons,
  capture,
  options,
  module,
  logs,
  queries,
  status,
  appearance,
  hotkeys,
  backup,
  about,
  startup,
  disclaimer,
  developer,
}

typedef SearchAccess = ({
  TargetPlatform platform,
  bool developer,
  bool crash,
  bool download,
  bool congestion,
  bool tv,
  bool authentication,
  bool controller,
  bool pac,
  bool customInterface,
  bool ipv6,
  bool traffic,
  bool geo,
  bool decryption,
  bool dav,
  bool tailnet,
  bool appAccess,
  bool textScale,
});

final _separators = RegExp(r'[\s_-]+');
String _fold(String value) => value.toLowerCase().replaceAll(_separators, '');

const _preferredAliasTargets = {
  'capture.modules',
  'access.access',
  'dns.nameserver',
  'profileDns.nameserver',
  'rules.rules',
  'about.checkUpdate',
  'home.themeMode',
};

class SettingsTarget {
  SettingsTarget(
    this.page,
    this.field,
    this.title,
    this.scope,
    this.parents,
    this.aliases,
    this.anchor,
    this.condition,
    this.expand,
  );

  final SettingsPage page;
  final String field;
  final String title;
  final String scope;
  final List<String> parents;
  final List<String> aliases;
  final String anchor;
  final String? condition;
  final List<String> expand;

  late final String id = '${page.name}.$field';
  String get label => title.contains(' · ') ? title : '$title · $scope';
  String get path => parents.join(' › ');

  late final _name = _fold(title);
  late final _field = _fold(field);
  late final _alias = aliases.map(_fold).toList();
  late final _path = _fold('$path $scope');
  late final _id = _fold(id);

  int _rank(String q) {
    if (_name == q) {
      return 0;
    }
    if (_alias.contains(q) && _preferredAliasTargets.contains(id)) {
      return 1;
    }
    if (_field == q || _id == q) {
      return 1;
    }
    if (_alias.contains(q)) {
      return 2;
    }
    if (_name.contains(q)) {
      return 3;
    }
    if (_field.contains(q)) {
      return 4;
    }
    if (_alias.any((a) => a.contains(q))) {
      return 5;
    }
    if (_path.contains(q) || _id.contains(q)) {
      return 6;
    }
    return -1;
  }
}

List<SettingsTarget> searchSettings(
  List<SettingsTarget> targets,
  String query,
) {
  final q = _fold(query);
  if (q.isEmpty) {
    return [];
  }
  final buckets = List.generate(7, (_) => <SettingsTarget>[]);
  final seen = <String>{};
  for (final target in targets) {
    final rank = target._rank(q);
    if (rank >= 0 && seen.add('${target.id}\u0000${target.scope}')) {
      buckets[rank].add(target);
    }
  }
  return buckets.expand((bucket) => bucket).toList();
}

List<SettingsTarget> settingsTargets(AppLocalizations l, SearchAccess access) {
  final index = _Index(l, access);
  index.home();
  index.networkFields();
  index.connections();
  index.coreFields();
  index.profilesFields();
  index.profileSettings();
  index.ruleFields();
  index.captureFields();
  index.systemFields();
  index.preferences();
  return index.result;
}

class _Index {
  _Index(this.l, this.access);

  final AppLocalizations l;
  final SearchAccess access;

  bool get android => access.platform == TargetPlatform.android;
  bool get linux => access.platform == TargetPlatform.linux;
  bool get windows => access.platform == TargetPlatform.windows;
  bool get mac => access.platform == TargetPlatform.macOS;
  bool get desktop => linux || windows || mac;

  final result = <SettingsTarget>[];
  late SettingsPage page;
  late List<String> parents;
  late String scope;
  late List<String> expand;

  void group(
    SettingsPage destination,
    List<String> path, {
    String? within,
    List<String> open = const [],
  }) {
    page = destination;
    parents = [l.settings, ...path];
    scope = within ?? l.searchGlobal;
    expand = open;
  }

  void add(
    String key,
    String title, [
    List<String> aliases = const [],
    String? at,
    String? condition,
  ]) {
    result.add(
      SettingsTarget(
        page,
        key,
        title,
        scope,
        parents,
        aliases,
        at ?? key,
        condition,
        expand,
      ),
    );
  }

  void fields(Map<String, String> entries) {
    entries.forEach((key, title) => add(key, title));
  }

  void overrides<K extends OverrideKey, M>(OverrideSpec<K, M> spec) {
    for (final k in spec.values) {
      if (k == TunOverrideKey.congestionController && !access.congestion) {
        continue;
      }
      final dns = k is DnsOverrideKey;
      final advanced = page == SettingsPage.dns && !dnsServerKeys.contains(k);
      result.add(
        SettingsTarget(
          page,
          k.path,
          spec.label(k, l),
          scope,
          [
            ...parents,
            if (advanced) l.advancedDns,
            if (advanced || page == SettingsPage.profileDns)
              spec.sectionOf(k, l),
          ],
          [
            if (k == DnsOverrideKey.nameserver) ...[
              'DNS',
              l.searchResolve,
              l.server,
              l.dnsServer,
            ],
            if (dns && k.path.startsWith('fake-ip')) 'fakeip',
            if (k.path.contains('route')) l.searchRoute,
          ],
          k.path,
          null,
          [...expand, if (advanced) 'advancedDns'],
        ),
      );
    }
  }

  List<String> get network => [l.networkRouting, l.networkAndCore];
  List<String> get core => [...network, l.coreAndGeneral];
  List<String> get profiles => [l.taskProfiles, l.profileManagement];
  List<String> get custom => [...profiles, l.customProfile];

  void home() {
    group(SettingsPage.home, []);
    fields({
      'security': l.securityTitle,
      'quick': l.taskFrequent,
      'profiles': l.taskProfiles,
      'network': l.networkRouting,
      'capture': l.captureTools,
      'system': l.systemBackup,
      'more': l.morePreferences,
    });
    group(SettingsPage.home, [l.securityTitle], open: ['security']);
    fields({
      'allowLan': l.allowLan,
      'externalController': l.externalController,
      'mitm.enable': l.httpsDecryption,
    });
    group(SettingsPage.home, [l.taskFrequent]);
    if (android) {
      add('vpn.enable', 'VPN');
    }
    if (desktop) {
      add('systemProxy', l.systemProxy);
      add('tun.enable', l.tun, ['TUN']);
    }
    add('mode', l.outboundMode, [l.rule, l.direct, l.global]);
    add('themeMode', l.themeMode, [
      l.searchNight,
      l.light,
      l.dark,
      'light',
      'dark',
    ]);
    add('glassQuality', l.irisGlassQuality, [
      l.irisGlassSmooth,
      l.irisGlassStandard,
      l.irisGlassFine,
    ]);
    group(SettingsPage.assistant, [l.taskFrequent]);
    add('assistant', l.aiHelper, [
      l.aiAsk,
      'AI',
      l.searchTroubleshoot,
      l.searchDiagnosis,
    ]);
    fields({
      'activation': l.aiCode,
      'quota': l.aiQuota,
      'question': l.aiPrompt,
      'preview': l.aiPreview,
      'send': l.aiSend,
      'confirm': l.aiConfirm,
      'receipt': l.aiReceipt,
    });
  }

  void networkFields() {
    group(SettingsPage.network, [l.networkRouting]);
    add('networkAndCore', l.networkAndCore, [
      l.network,
      l.taskNetwork,
      l.taskCore,
    ]);
    group(SettingsPage.network, network);
    fields({
      'vpnAndTun': l.vpnAndTun,
      'runtimeAndMesh': l.runtimeAndMesh,
      'autoRun': l.autoRun,
    });
    group(SettingsPage.network, [...network, l.vpnAndTun]);
    if (android) {
      add(
        'inet6Address',
        l.vpnAddress('IPv6'),
        [],
        access.ipv6 ? null : 'ipv6',
        access.ipv6 ? null : 'IPv6',
      );
      fields({
        'systemProxy': l.systemProxy,
        'allowBypass': l.allowBypass,
        'inet4Address': l.vpnAddress('IPv4'),
        'ipv6': 'IPv6',
        'dnsHijacking': l.dnsHijacking,
        'mtu': 'MTU',
        'routeAddress': l.routeAddress,
        'routeExcludeAddress': l.routeExcludeAddress,
      });
      if (access.congestion) {
        add('congestionController', l.congestionController);
      }
    } else if (desktop) {
      add('pacMode', l.pacMode);
      add(
        'pacScript',
        l.pacScript,
        [],
        access.pac ? null : 'pacMode',
        access.pac ? null : l.pacMode,
      );
      if (windows) {
        add('loopback', l.loopback);
      }
    }
    add(
      'bypassDomain',
      l.bypassDomain,
      [l.searchBypass],
      desktop && access.pac ? 'pacMode' : null,
      desktop && access.pac ? '${l.pacMode} · ${l.disabled}' : null,
    );
    add('bypassPrivateRoute', l.bypassPrivateRoute, [
      l.searchBypass,
      l.searchRoute,
    ]);
    if (desktop) {
      group(SettingsPage.network, [
        ...network,
        l.tun,
      ], within: l.searchOverrides);
      add('tunOverrideKeys', l.overrideEntries, ['TUN']);
      overrides(appTunOverrideSpec(isLinux: linux, isWindows: windows));
    }
  }

  void connections() {
    group(SettingsPage.demand, [...network, l.runtimeAndMesh]);
    add('onDemand', l.onDemand);
    group(SettingsPage.demand, [...parents.skip(1), l.onDemand]);
    fields({
      'excludeSSIDs': l.excludeSsids,
      'add': l.addSsid,
      'selectAll': l.selectAll,
      'delete': l.delete,
    });
    if (android) {
      add('battery', l.ignoreBatteryOptimization);
    }
    if (!linux) {
      add('location', l.locationPermission);
    }
    group(SettingsPage.tailscale, [...network, l.runtimeAndMesh]);
    add('tailscale', l.tailscale);
    group(SettingsPage.tailscale, [...network, l.runtimeAndMesh, l.tailscale]);
    for (final (id, title) in [
      ('devices', l.meshDevices),
      ('exitNode', l.exitNode),
      ('reconnect', l.tailnetReconnect),
      ('signOut', l.signOut),
    ]) {
      add(
        id,
        title,
        [],
        access.tailnet ? null : 'enable',
        access.tailnet ? null : l.enableTailscale,
      );
    }
    fields({
      'enable': l.enableTailscale,
      'hostname': l.deviceName,
      'authKey': l.authKey,
      'controlUrl': l.controlServer,
      'ephemeral': l.ephemeralDevice,
      'acceptRoutes': l.acceptSubnetRoutes,
      'exitNodeAllowLanAccess': l.exitNodeLanAccess,
      'inbound.tcp': 'TCP',
      'inbound.udp': 'UDP',
      'signIn': l.signIn,
      'tailscaleDialerProxy': l.tailnetProxy,
    });
    if (android) {
      _accessFields();
    }
  }

  void _accessFields() {
    group(SettingsPage.access, [l.networkRouting]);
    add('access', l.accessControl, [
      l.searchApp,
      l.formerAccessControl,
      l.appAccessControl,
      l.searchAppAccess,
      l.searchBlacklist,
      l.searchWhitelist,
      'App',
      l.taskNetwork,
    ]);
    group(SettingsPage.access, [l.networkRouting, l.accessControl]);
    for (final (key, label) in [
      ('acceptList', l.whitelistMode),
      ('rejectList', l.blacklistMode),
    ]) {
      add(
        key,
        label,
        [],
        access.appAccess ? 'mode' : 'enable',
        access.appAccess ? null : l.accessControl,
      );
    }
    fields({
      'enable': l.enabled,
      'mode': l.mode,
      'sort': l.sort,
      'isFilterSystemApp': l.systemApp,
      'isFilterNonInternetApp': l.noNetworkApp,
      'smart': l.intelligentSelected,
      'import': l.clipboardImport,
      'export': l.clipboardExport,
      'permission': l.authorize,
    });
  }

  void coreFields() {
    group(SettingsPage.core, network, open: ['core']);
    add('core', l.coreAndGeneral, [l.general]);
    group(SettingsPage.core, core, open: ['core']);
    fields({
      'ports': l.portsAndConnections,
      'behavior': l.behaviorAndPrivacy,
      'hostsAndAuth': l.hostsAndAuth,
    });
    group(
      SettingsPage.ports,
      [...core, l.portsAndConnections],
      open: ['core', 'ports'],
    );
    fields({
      'mixedPort': l.mixedPort,
      'port': l.port,
      'socksPort': l.socksPort,
      if (!windows) 'redirPort': l.redirPort,
      if (linux || android) 'tproxyPort': l.tproxyPort,
    });
    group(SettingsPage.core, [...core, l.portsAndConnections], open: ['core']);
    for (final (key, title) in [
      ('secret', l.externalControllerSecret),
      ('externalControllerCors', l.externalControllerCors),
    ]) {
      add(
        key,
        title,
        [if (key.endsWith('Cors')) 'CORS'],
        access.controller ? null : 'externalController',
        access.controller ? null : l.externalController,
      );
    }
    fields({
      'allowLan': l.allowLan,
      'externalController': l.externalController,
      'delayTestTimeout': l.delayTestTimeout,
    });
    _coreHostsAndBehavior();
  }

  void _coreHostsAndBehavior() {
    group(SettingsPage.core, [...core, l.hostsAndAuth], open: ['core']);
    add('hosts', 'Hosts', [l.searchHosts]);
    add('appendSystemDns', l.appendSystemDns);
    add('authentication.enable', l.authentication);
    for (final (name, title) in [
      ('username', l.account),
      ('password', l.password),
    ]) {
      add(
        'authentication.$name',
        title,
        [name],
        access.authentication ? null : 'authentication.enable',
        access.authentication ? null : l.authentication,
      );
    }
    group(SettingsPage.core, [...core, l.behaviorAndPrivacy], open: ['core']);
    add('globalUa', l.userAgent, ['UA']);
    add('userAgents', l.searchAgents, ['UA']);
    add(
      'findProcessMode',
      l.alwaysFindProcess,
      [],
      access.traffic ? 'trafficStatistics' : null,
      access.traffic ? '${l.trafficUsage} · ${l.disabled}' : null,
    );
    fields({
      'checkCertificate': l.checkCertificate,
      'closeConnections': l.autoCloseConnections,
      'onlyStatisticsProxy': l.onlyStatisticsProxy,
      'trafficStatistics': l.trafficUsage,
    });
    if (desktop) {
      fields({
        'interfaceNameMode': l.interfaceNameMode,
        'disableKeepAlive': l.disableKeepAlive,
        'keepAliveIdle': l.keepAliveIdle,
        'keepAliveInterval': l.keepAliveIntervalDesc,
        if (linux) 'routingMark': l.routingMark,
      });
      add(
        'interfaceName',
        l.interfaceName,
        [],
        access.customInterface ? null : 'interfaceNameMode',
        access.customInterface ? null : l.interfaceNameModeCustom,
      );
    }
    group(
      SettingsPage.core,
      [...core, l.behaviorAndPrivacy, l.core],
      within: l.searchOverrides,
      open: ['core'],
    );
    add('generalOverrideKeys', l.overrideEntries);
    overrides(generalOverrideSpec);
    group(SettingsPage.dns, [l.networkRouting], within: l.searchOverrides);
    add('dnsOverrideKeys', l.globalDnsTitle, [l.taskCore, l.searchDns]);
    group(SettingsPage.dns, [
      l.networkRouting,
      l.dnsServer,
    ], within: l.searchOverrides);
    add('advancedDns', l.advancedDns);
    overrides(const DnsView().spec);
  }

  void systemFields() {
    group(SettingsPage.appearance, [l.systemBackup]);
    add('theme', l.appearanceLanguage, [l.taskAppearance, l.theme, l.language]);
    group(SettingsPage.appearance, [l.systemBackup, l.appearanceLanguage]);
    fields({
      'locale': l.language,
      'themeMode': l.themeMode,
      'pureBlack': l.pureBlack,
      'systemFontFamily': l.fontFamily,
      'textScale.enable': l.textScale,
      'floatingNavigationBar': l.navigationBarStyle,
      'tabAnimation': l.tabAnimation,
      'liquidGlass': l.liquidGlass,
      'filledPrefixIcons': l.filledIcons,
      if (mac || windows) 'sidebarBlur': l.backgroundBlur,
    });
    add(
      'textScale.scale',
      l.textScalePreview,
      [],
      access.textScale ? null : 'textScale.enable',
      access.textScale ? null : l.textScale,
    );
    if (desktop) {
      group(SettingsPage.hotkeys, [l.systemBackup, l.appearanceLanguage]);
      add('hotkeys', l.shortcutTitle, [l.searchKeys, l.hotkeyManagement]);
      group(SettingsPage.hotkeys, [
        l.systemBackup,
        l.appearanceLanguage,
        l.shortcutTitle,
      ], within: l.shortcutTitle);
      for (final action in HotAction.values) {
        add(action.name, action.localizedLabel(l));
      }
    }
    backupFields();
  }

  void backupFields() {
    group(SettingsPage.backup, [l.systemBackup]);
    add('backup', l.backupAndRestore, [
      l.taskPrivacy,
      l.backup,
      l.restore,
      'WebDAV',
    ]);
    group(SettingsPage.backup, [l.systemBackup, l.backupAndRestore, l.local]);
    add('localBackup', l.backup, [l.exportFile]);
    add('localRestore', l.restore, [l.import]);
    group(
      SettingsPage.backup,
      [l.systemBackup, l.backupAndRestore, l.options],
      open: ['options'],
    );
    fields({
      'restoreStrategy': l.restoreStrategy,
      'config': l.restoreOnlyConfig,
      'all': l.restoreAllData,
    });
    group(
      SettingsPage.backup,
      [l.systemBackup, l.backupAndRestore, 'WebDAV'],
      within: 'WebDAV',
      open: ['remote'],
    );
    add('bind', l.bind);
    for (final entry in {
      'WebDAV.address': l.address,
      'WebDAV.account': l.account,
      'WebDAV.password': l.password,
      'connectivity': l.connectivity,
      'remoteBackup': l.backup,
      'remoteRestore': l.restore,
      'delete': l.delete,
      'WebDAV.fileName': l.file,
    }.entries) {
      add(
        entry.key,
        entry.value,
        [],
        access.dav ? null : 'bind',
        access.dav ? null : l.bind,
      );
    }
  }

  void preferences() {
    group(SettingsPage.about, [l.systemBackup]);
    add('about', l.aboutUpdates, [l.about, l.taskAppearance]);
    group(SettingsPage.about, [l.systemBackup, l.aboutUpdates]);
    add('checkUpdate', l.checkUpdate, [
      l.searchUpgrade,
      l.searchVersion,
      l.update,
    ]);
    fields({
      'autoCheckUpdate': l.autoCheckUpdate,
      'updateChannel': l.updateChannel,
      'project': l.project,
      'core': l.core,
      'ui': l.ui,
      'license': l.disclaimerLicenseTitle,
    });
    group(SettingsPage.startup, [l.morePreferences], open: ['more']);
    add('startup', l.startupAndBackground, [l.taskAppearance]);
    group(
      SettingsPage.startup,
      [l.morePreferences, l.startupAndBackground],
      open: ['more'],
    );
    fields({
      'autoLaunch': l.autoLaunch,
      'minimizeOnExit': l.minimizeOnExit,
      if (desktop) 'silentLaunch': l.silentLaunch,
      if (android) ...{
        'hidden': l.exclude,
        'showNotificationStopAction': l.showNotificationStopAction,
      },
      if (mac) ...{
        'showTrayTitle': l.speedStatistics,
        'monochromeTrayIcon': l.monochromeIcon,
      },
    });
    group(SettingsPage.disclaimer, [l.morePreferences], open: ['more']);
    add('disclaimer', l.disclaimer, [l.taskAppearance]);
    if (access.developer) {
      group(SettingsPage.developer, [l.morePreferences], open: ['more']);
      add('developerMode', l.developerOptions, [l.developerMode, l.taskLogs]);
      group(
        SettingsPage.developer,
        [l.morePreferences, l.developerOptions],
        open: ['more'],
      );
      fields({
        'cache': l.pruneCache,
        'clear': l.clearData,
        'message': l.messageTest,
        'logs': l.logsTest,
        'status': l.liveStatusTest,
        if (access.download) 'download': l.updateDownloadTest,
        if (access.crash) 'crash': l.crashTest,
      });
    }
  }
}
