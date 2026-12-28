part of 'settings_targets.dart';

extension _ObjectTargets on _Index {
  void profilesFields() {
    group(SettingsPage.profiles, [l.taskProfiles]);
    add('profiles', l.profileManagement, [l.profiles, l.formerTaskProfiles]);
    group(SettingsPage.profiles, profiles);
    if (android && access.tv) {
      add('phone', l.sendFromPhone, [l.searchPhone]);
    }
    fields({
      'switch': l.profile,
      'add': l.addProfile,
      'file': l.importFile,
      'url': l.importUrl,
      'import': l.import,
      'custom': l.customProfile,
      'update': l.update,
      'delete': l.delete,
      'scan': l.qrcode,
      'batch': l.batchImport,
      'sort': l.profilesSort,
      'preview': l.preview,
      'subscriptionInfo': l.subscriptionInfo,
      'rename': l.rename,
      'sync': l.sync,
      'runtime': l.runtimeConfig,
      'copy': l.copyLink,
      'export': l.exportFile,
    });
    group(SettingsPage.edit, [...profiles, l.edit], within: l.searchProfile);
    fields({
      'label': l.name,
      'url': l.url,
      'ageSecretKey': l.ageSecretKey,
      'trustInbounds': l.trustSubscription,
      'yaml': 'YAML',
      'autoUpdate': l.autoUpdate,
      'autoUpdateDuration': l.autoUpdateInterval,
      'upload': l.upload,
      'save': l.save,
    });
    group(
      SettingsPage.extend,
      [...profiles, l.extend],
      within: l.searchProfile,
    );
    fields({
      'extend': l.extend,
      'apply': l.applyNow,
      'global': l.globalAddedRules,
      'added': l.addedRules,
      'disable': l.disabled,
      'routing': l.searchRouting,
      'script': l.script,
      'exitTargets': l.customExit,
    });
    group(SettingsPage.custom, custom, within: l.searchProfile);
    fields({
      'importUrl': l.importUrl,
      'importFile': l.importFile,
      'runtime': l.runtimeConfig,
      'more': l.more,
    });
    group(
      SettingsPage.groups,
      [...custom, l.proxyGroup],
      within: l.searchProfile,
    );
    fields({
      'groups': l.proxyGroup,
      'name': l.name,
      'type': l.proxyType,
      'icon': l.icon,
      'proxies': l.proxies,
      'use': l.providers,
      'filter': l.filter,
      'excludeFilter': l.excludeFilter,
      'sort': l.sort,
    });
    for (final option in ProxyGroupOption.values) {
      add(option.name, option.label(l));
    }
    providerFields();
  }

  void providerFields() {
    group(
      SettingsPage.providers,
      [...custom, l.providers],
      within: l.searchProfile,
    );
    fields({
      'providers': l.providers,
      'name': l.name,
      'type': l.proxyType,
      'url': l.url,
      'path': l.searchPath,
      'interval': l.autoUpdateInterval,
      'proxy': l.proxies,
      'filter': l.filter,
      'excludeFilter': l.excludeFilter,
      'memberLayout': l.layout,
      'healthCheck.url': l.testUrl,
      'healthCheck.interval': l.testInterval,
      'healthCheck.timeout': l.timeout,
      'healthCheck.lazy': l.testWhenUsed,
      'healthCheck.expectedStatus': l.expectedStatus,
      'additionalPrefix': l.additionalPrefix,
      'additionalSuffix': l.additionalSuffix,
      'udp': 'UDP',
      'skipCertVerify': l.skipServerCertVerify,
      'ipVersion': l.ipVersion,
    });
  }

  void profileSettings() {
    group(SettingsPage.profileDns, custom, within: l.searchProfile);
    add('dnsOverrideKeys', l.profileDnsTitle, [
      'DNS',
      l.searchDns,
      '${l.customProfile} DNS',
      l.searchProfileDns,
    ]);
    group(SettingsPage.profileDns, [...custom, 'DNS'], within: l.searchProfile);
    overrides(DnsView.profile(0).spec);
    add('yaml', l.quickEdit, ['YAML']);
    for (final (dest, name, key) in [
      (SettingsPage.dialers, l.dialerProxy, 'dialerProxy'),
      (SettingsPage.ntp, 'NTP', 'ntpOverrideKeys'),
      (SettingsPage.sniffer, l.sniffer, 'snifferOverrideKeys'),
      if (desktop) (SettingsPage.profileTun, l.tun, 'tunOverrideKeys'),
    ]) {
      group(dest, [...custom, l.more], within: l.searchProfile, open: ['more']);
      add(key, name);
      group(
        dest,
        [...custom, l.more, name],
        within: l.searchProfile,
        open: ['more'],
      );
      switch (dest) {
        case SettingsPage.ntp:
          overrides(NtpView(0).spec);
        case SettingsPage.sniffer:
          overrides(SnifferView(0).spec);
          for (final protocol in ['HTTP', 'TLS', 'QUIC']) {
            final prefix = 'sniff.$protocol';
            add('$prefix.ports', l.ports, [protocol], prefix);
            add('$prefix.overrideDest', l.overrideDestination, [
              protocol,
            ], prefix);
          }
        case SettingsPage.profileTun:
          overrides(TunView(0, isLinux: linux, isWindows: windows).spec);
        default:
          continue;
      }
      if (dest != SettingsPage.profileTun) {
        add('yaml', l.quickEdit, ['YAML']);
      }
    }
  }

  void ruleFields() {
    final rules = [l.taskProfiles, l.ruleManagement];
    final resources = [...rules, l.advancedResources];
    final terms = [
      l.rules,
      l.searchRouting,
      l.addedRules,
      l.searchRules,
      'rule',
      l.resources,
      l.profileResources,
    ];
    group(SettingsPage.rules, [l.taskProfiles]);
    add('rules', l.ruleManagement, terms);
    for (final local in [false, true]) {
      final title = local ? l.profileRulesTitle : l.globalAddedRules;
      group(
        local ? SettingsPage.profileRules : SettingsPage.rules,
        local ? custom : rules,
        within: local ? l.searchProfile : l.searchGlobal,
      );
      add('list', title, terms);
      group(page, [...(local ? custom : rules), title], within: scope);
      fields({
        'type': l.rule,
        'payload': l.content,
        if (local) 'target': l.target else 'policy': l.ruleTarget,
        'no-resolve': l.noResolve,
        'src': l.source,
        'sort': l.sort,
        'add': l.addRule,
        'selectAll': l.selectAll,
        'delete': l.delete,
      });
    }
    group(SettingsPage.scripts, rules);
    add('scripts', l.script, terms);
    group(SettingsPage.scripts, [...rules, l.script]);
    fields({
      'label': l.name,
      'url': l.url,
      'content': l.content,
      'sync': l.sync,
    });
    group(SettingsPage.resources, rules, open: ['advanced']);
    add('advanced', l.advancedResources, terms);
    add('resources', l.resources, terms);
    group(
      SettingsPage.resources,
      [...resources, l.resources],
      open: ['advanced'],
    );
    add(
      'geoUpdateInterval',
      l.resourceUpdateInterval,
      [],
      access.geo ? null : 'geoAutoUpdate',
      access.geo ? null : l.autoUpdate,
    );
    fields({
      'geoXUrl': l.geoResources,
      'geoAutoUpdate': l.autoUpdate,
      'geoXUrl.mmdb': 'MMDB',
      'geoXUrl.asn': 'ASN',
      'geoXUrl.geosite': 'GeoSite',
      'update': l.update,
      'reset': l.reset,
      'copy': l.copyLink,
      'sync': l.sync,
      'app': l.app,
      'file': l.file,
    });
    resourceEditors(resources);
  }

  void resourceEditors(List<String> resources) {
    group(SettingsPage.proxy, resources, open: ['advanced']);
    add('proxy', l.localProxies, [l.searchNodes, l.proxies]);
    group(
      SettingsPage.proxy,
      [...resources, l.localProxies],
      within: l.localProxies,
      open: ['advanced'],
    );
    fields({
      'name': l.name,
      'type': l.proxyType,
      'server': l.server,
      'port': l.port,
      'udp': 'UDP',
    });
    for (final field in ProxyField.values) {
      add(field.name, field.label(l), [
        field.path.join('.'),
        if (field == ProxyField.plugin) l.searchPlugin,
      ]);
    }
    group(
      SettingsPage.ruleProviders,
      [...resources, l.ruleProviders],
      open: ['advanced'],
    );
    fields({
      'providers': l.ruleProviders,
      'label': l.name,
      'url': l.url,
      'behavior': l.searchBehavior,
      'format': l.searchFormat,
      'content': l.content,
    });
    group(SettingsPage.filters, [...resources, l.filters], open: ['advanced']);
    fields({'filters': l.filters, 'label': l.name, 'regex': l.regex});
    group(SettingsPage.icons, [...resources, l.iconSets], open: ['advanced']);
    fields({
      'icons': l.iconSets,
      'name': l.name,
      'url': l.url,
      'import': l.importFile,
      'sync': l.sync,
      'preview': l.preview,
      'delete': l.delete,
    });
  }

  void captureFields() {
    final capture = [l.captureTools, l.captureModules];
    group(SettingsPage.capture, [l.captureTools]);
    add('modules', l.captureModules, [
      l.taskPrivacy,
      l.searchPlugin,
      l.mitmModules,
      'MITM',
      'HTTP ${l.httpCapture}',
      l.searchCapture,
      'MITM ${l.mitmModules}',
      l.httpCapture,
    ]);
    group(SettingsPage.capture, capture);
    add(
      'capture',
      l.httpCapture,
      [],
      access.decryption ? null : 'mitm.enable',
      access.decryption ? null : l.httpsDecryption,
    );
    add(
      'captureEntries',
      l.details(l.httpCapture),
      [],
      access.decryption ? null : 'mitm.enable',
      access.decryption ? null : l.httpsDecryption,
    );
    fields({
      'hostname': l.hostname,
      'exclude': l.mitmExcludeHost,
      'import': l.import,
      'enable': l.enabled,
      'sort': l.sort,
      'update': l.update,
      'delete': l.delete,
      'detail': l.mitmModule,
      'new': l.mitmNewModule,
      'file': l.importFile,
      'url': l.importUrl,
    });
    group(SettingsPage.capture, [...capture, l.certificate]);
    fields({
      'certificate': l.certificate,
      'trustedFingerprint': l.certFingerprint,
      'generate': l.generateCertificate,
      'install': l.installCertificate,
      'export': l.exportCertificate,
      'trust': l.searchTrust,
      'remove': l.removeCertificate,
      'regenerate': l.regenerateCertificate,
    });
    group(SettingsPage.options, [...capture, l.options]);
    fields({
      'options': l.options,
      'skipServerCertVerify': l.skipServerCertVerify,
      'autoQuicBlock': l.blockQuic,
      'h2': l.http2,
      'decryptUntrusted': l.decryptUntrusted,
    });
    _moduleAndDiagnosticFields(capture);
  }

  void _moduleAndDiagnosticFields(List<String> capture) {
    group(
      SettingsPage.module,
      [...capture, l.mitmModule],
      within: l.mitmModule,
    );
    fields({
      'source': l.source,
      'edit': l.edit,
      'arguments': l.arguments,
      'attachments': l.mitmAttachments,
      'fetch': l.mitmResourcesFetch,
      'network': l.mitmNetworkChanges,
      'ignored': l.mitmIgnoredLines,
      'run': l.script,
      'routing': l.mitmRoutingRules,
    });
    group(
      SettingsPage.module,
      [...capture, l.mitmModule, l.rules],
      within: l.mitmModule,
    );
    for (final item in MitmList.values) {
      add(item.key, item.localizedLabel(l));
    }
    final diagnostics = [l.captureTools, l.diagnosticsTitle];
    group(SettingsPage.logs, [l.captureTools]);
    add('diagnostics', l.diagnosticsTitle, [
      l.taskLogs,
      l.logs,
      l.searchDiagnosis,
      l.searchTroubleshoot,
      'AI',
      l.aiAsk,
    ]);
    group(SettingsPage.logs, diagnostics);
    add('openLogs', l.logcat);
    add('logs', l.liveLogs, [l.logs]);
    group(SettingsPage.logs, [...diagnostics, l.liveLogs]);
    fields({
      'logLevel': l.logLevel,
      'filter': l.filter,
      'export': l.exportLogs,
      'copy': l.copy,
      'details': l.details(l.log),
    });
    group(SettingsPage.queries, diagnostics);
    add('dns', l.dnsQueries);
    group(SettingsPage.status, diagnostics);
    add('status', l.statusMemory);
    group(SettingsPage.status, [...diagnostics, l.statusMemory]);
    fields({'service': l.serviceStatus, 'memory': l.memoryInfo});
  }
}
