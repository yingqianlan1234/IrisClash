import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/form/form.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/mitm.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/config/network.dart';
import 'package:fl_clash/views/config/on_demand.dart';
import 'package:fl_clash/views/config/override.dart';
import 'package:fl_clash/views/config/tailscale.dart';
import 'package:fl_clash/views/config/user_agents.dart';
import 'package:fl_clash/views/settings_location.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'general/overrides.dart';
part 'general/port_form.dart';

class UaItem extends ConsumerWidget {
  const UaItem({super.key});

  @override
  Widget build(BuildContext context, ref) {
    final appLocalizations = context.appLocalizations;
    final globalUa = ref.watch(
      patchClashConfigProvider.select((state) => state.globalUa),
    );
    return ListItem.open(
      title: Text(appLocalizations.userAgent),
      subtitle: Text(globalUa ?? appLocalizations.defaultText),
      widget: const UserAgentsView(),
    );
  }
}

class DelayTestTimeoutItem extends ConsumerWidget {
  const DelayTestTimeoutItem({super.key});

  @override
  Widget build(BuildContext context, ref) {
    return ConfigOptionsItem<int>(
      title: (l) => l.delayTestTimeout,
      options: delayTestTimeoutOptions,
      textBuilder: (value) => '$value ms',
      selector: appSettingProvider.select((state) => state.delayTestTimeout),
      onChanged: (ref, value) => ref
          .read(appSettingProvider.notifier)
          .update((state) => state.copyWith(delayTestTimeout: value)),
    );
  }
}

class FindProcessItem extends ConsumerWidget {
  const FindProcessItem({super.key});

  @override
  Widget build(BuildContext context, ref) {
    final forced = ref.watch(
      appSettingProvider.select((state) => state.trafficStatistics),
    );
    return ConfigToggleItem(
      title: (l) => l.alwaysFindProcess,
      enabled: !forced,
      selector: patchClashConfigProvider.select(
        (state) => forced || state.findProcessMode == FindProcessMode.always,
      ),
      onChanged: (ref, value) => ref
          .read(patchClashConfigProvider.notifier)
          .update(
            (state) => state.copyWith(
              findProcessMode: value
                  ? FindProcessMode.always
                  : FindProcessMode.strict,
            ),
          ),
    );
  }
}

class PortItem extends ConsumerWidget {
  const PortItem({super.key});

  Future<void> handleShowPortForm(BuildContext context) async {
    await showFormSheet<void>(
      context: context,
      builder: (_) => const _PortForm(),
    );
  }

  @override
  Widget build(BuildContext context, ref) {
    final appLocalizations = context.appLocalizations;
    final mixedPort = ref.watch(
      patchClashConfigProvider.select((state) => state.mixedPort),
    );
    return ListItem(
      title: Text(appLocalizations.port),
      subtitle: Text('$mixedPort'),
      onTap: () {
        handleShowPortForm(context);
      },
    );
  }
}

class HostsItem extends ConsumerWidget {
  const HostsItem({super.key});

  @override
  Widget build(BuildContext context, ref) {
    final appLocalizations = context.appLocalizations;
    final hosts = ref.watch(
      patchClashConfigProvider.select((state) => state.hosts),
    );
    final taken =
        ref.watch(mitmTakeoverProvider).value?.hosts ??
        const <String, String>{};
    return ListItem.open(
      title: const Text('Hosts'),
      subtitle: Text(
        hosts.isEmpty
            ? appLocalizations.none
            : appLocalizations.itemsCount(hosts.length),
      ),
      widget: MapEditView(
        title: 'Hosts',
        entries: hosts,
        keyMaxLength: TextInputLimits.domain,
        valueMaxLength: TextInputLimits.hostValue,
        titleBuilder: (item) => Text(item.key),
        subtitleBuilder: (item) => Text(
          [
            item.value,
            if (taken[item.key] case final module?)
              appLocalizations.mitmChangeReplacedBy(module),
          ].join('\n'),
        ),
      ),
      onChanged: (value) {
        if (value is! Map<String, String>) {
          return;
        }
        ref
            .read(patchClashConfigProvider.notifier)
            .update((state) => state.copyWith(hosts: value));
      },
    );
  }
}

class AuthenticationItem extends ConsumerWidget {
  const AuthenticationItem({super.key});

  @override
  Widget build(BuildContext context, ref) {
    return ConfigToggleItem(
      title: (l) => l.authentication,
      selector: networkSettingProvider.select(
        (state) => state.authentication.enable,
      ),
      onChanged: (ref, value) =>
          ref.read(networkSettingProvider.notifier).update((state) {
            var authentication = state.authentication.copyWith(enable: value);
            if (value && authentication.username.isEmpty) {
              authentication = authentication.copyWith(
                username: generateRandomSecret(8),
                password: generateRandomSecret(16),
              );
            }
            return state.copyWith(authentication: authentication);
          }),
    );
  }
}

class AuthenticationAccountItem extends ConsumerWidget {
  const AuthenticationAccountItem({super.key});

  @override
  Widget build(BuildContext context, ref) {
    return ConfigTextItem(
      title: (l) => l.account,
      maxLength: TextInputLimits.userName,
      keyboardType: TextInputType.url,
      selector: networkSettingProvider.select(
        (state) => state.authentication.username,
      ),
      // mihomo and the Dart proxy string both split user:pass on the first
      // colon, so a colon in the username breaks authentication.
      normalize: (value) => value.trim().replaceAll(':', ''),
      onChanged: (ref, value) => ref
          .read(networkSettingProvider.notifier)
          .update((state) => state.copyWith.authentication(username: value)),
    );
  }
}

class AuthenticationPasswordItem extends ConsumerWidget {
  const AuthenticationPasswordItem({super.key});

  @override
  Widget build(BuildContext context, ref) {
    return ConfigTextItem(
      title: (l) => l.password,
      maxLength: TextInputLimits.password,
      keyboardType: TextInputType.url,
      selector: networkSettingProvider.select(
        (state) => state.authentication.password,
      ),
      normalize: (value) => value.trim(),
      onChanged: (ref, value) => ref
          .read(networkSettingProvider.notifier)
          .update((state) => state.copyWith.authentication(password: value)),
    );
  }
}

class ExternalControllerSecretItem extends ConsumerWidget {
  const ExternalControllerSecretItem({super.key});

  @override
  Widget build(BuildContext context, ref) {
    return ConfigTextItem(
      title: (l) => l.externalControllerSecret,
      maxLength: TextInputLimits.password,
      keyboardType: TextInputType.url,
      selector: patchClashConfigProvider.select((state) => state.secret),
      normalize: (value) => value.trim(),
      onChanged: (ref, value) => ref
          .read(patchClashConfigProvider.notifier)
          .update((state) => state.copyWith(secret: value)),
    );
  }
}

ConfigToggleItem _clashToggle({
  required ConfigLabel title,
  required bool Function(PatchClashConfig state) select,
  required PatchClashConfig Function(PatchClashConfig state, bool value) update,
}) {
  return ConfigToggleItem(
    title: title,
    selector: patchClashConfigProvider.select(select),
    onChanged: (ref, value) => ref
        .read(patchClashConfigProvider.notifier)
        .update((state) => update(state, value)),
  );
}

ConfigToggleItem _appSettingToggle({
  required ConfigLabel title,
  required bool Function(AppSettingProps state) select,
  required AppSettingProps Function(AppSettingProps state, bool value) update,
}) {
  return ConfigToggleItem(
    title: title,
    selector: appSettingProvider.select(select),
    onChanged: (ref, value) => ref
        .read(appSettingProvider.notifier)
        .update((state) => update(state, value)),
  );
}

ConfigToggleItem lanSwitch() => _clashToggle(
  title: (l) => l.allowLan,
  select: (state) => state.allowLan,
  update: (state, value) => state.copyWith(allowLan: value),
);

ConfigToggleItem controllerSwitch() => _clashToggle(
  title: (l) => l.externalController,
  select: (state) => state.externalController == ExternalControllerStatus.open,
  update: (state, value) => state
      .copyWith(
        externalController: value
            ? ExternalControllerStatus.open
            : ExternalControllerStatus.close,
      )
      .ensureControllerSecret(),
);

ConfigToggleItem logCaptureSwitch() => _appSettingToggle(
  title: (l) => l.logcat,
  select: (state) => state.openLogs,
  update: (state, value) => state.copyWith(openLogs: value),
);

ConfigToggleItem autoRunSwitch() => _appSettingToggle(
  title: (l) => l.autoRun,
  select: (state) => state.autoRun,
  update: (state, value) => state.copyWith(autoRun: value),
);

List<Widget> launchItems() => [
  if (system.isDesktop || system.isAndroid)
    _appSettingToggle(
      title: (l) => l.autoLaunch,
      select: (state) => state.autoLaunch,
      update: (state, value) => state.copyWith(autoLaunch: value),
    ),
  if (system.isDesktop)
    _appSettingToggle(
      title: (l) => l.silentLaunch,
      select: (state) => state.silentLaunch,
      update: (state, value) => state.copyWith(silentLaunch: value),
    ),
];

List<Widget> backgroundItems() => [
  _appSettingToggle(
    title: (l) => l.minimizeOnExit,
    select: (state) => state.minimizeOnExit,
    update: (state, value) => state.copyWith(minimizeOnExit: value),
  ),
  if (system.isAndroid) ...[
    _appSettingToggle(
      title: (l) => l.exclude,
      select: (state) => state.hidden,
      update: (state, value) => state.copyWith(hidden: value),
    ),
    _appSettingToggle(
      title: (l) => l.showNotificationStopAction,
      select: (state) => state.showNotificationStopAction,
      update: (state, value) =>
          state.copyWith(showNotificationStopAction: value),
    ),
  ],
];

List<Widget> trayItems() => [
  _appSettingToggle(
    title: (l) => l.speedStatistics,
    select: (s) => s.showTrayTitle,
    update: (s, value) => s.copyWith(showTrayTitle: value),
  ),
  _appSettingToggle(
    title: (l) => l.monochromeIcon,
    select: (s) => s.monochromeTrayIcon,
    update: (s, value) => s.copyWith(monochromeTrayIcon: value),
  ),
];

class GeneralView extends StatefulWidget {
  const GeneralView({super.key, this.expandCore = true});

  final bool expandCore;

  @override
  State<GeneralView> createState() => _GeneralViewState();
}

class _GeneralViewState extends State<GeneralView> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded =
        widget.expandCore ||
        (SettingsLocation.read(context)?.expand.contains('core') ?? false);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    return BaseScaffold(
      title: l.networkAndCore,
      body: NetworkListView(
        sections: [
          locateSetting(
            context,
            'runtimeAndMesh',
            generateSection(
              title: l.runtimeAndMesh,
              items: [
                locateSetting(context, 'autoRun', autoRunSwitch()),
                locateSetting(context, 'onDemand', const OnDemandEntry()),
                locateSetting(context, 'tailscale', const TailscaleEntry()),
              ],
              footer: l.autoRunDesc,
            ),
          ),
          generateSection(
            items: [
              locateSetting(
                context,
                'core',
                Semantics(
                  expanded: _expanded,
                  child: ListItem(
                    title: Text(l.coreAndGeneral),
                    trailing: GlyphIcon(
                      _expanded
                          ? AppGlyphs.chevronDown
                          : AppGlyphs.chevronForward,
                    ),
                    onTap: () => setState(() => _expanded = !_expanded),
                  ),
                ),
              ),
            ],
          ),
          IrisDisclosure(open: _expanded, child: const _GeneralSections()),
        ],
      ),
    );
  }
}

class _GeneralSections extends ConsumerWidget {
  const _GeneralSections();

  List<Widget> _inboundItems(
    BuildContext context, {
    required bool externalController,
  }) {
    return [
      locateSetting(context, 'ports', const PortItem()),
      locateSetting(context, 'allowLan', lanSwitch()),
      locateSetting(context, 'externalController', controllerSwitch()),
      if (externalController) ...[
        locateSetting(context, 'secret', const ExternalControllerSecretItem()),
        locateSetting(
          context,
          'externalControllerCors',
          _clashToggle(
            title: (l) => l.externalControllerCors,
            select: (state) => state.externalControllerCors,
            update: (state, value) =>
                state.copyWith(externalControllerCors: value),
          ),
        ),
      ],
      locateSetting(context, 'delayTestTimeout', const DelayTestTimeoutItem()),
    ];
  }

  List<Widget> _connectionItems(BuildContext context) {
    return [
      locateSetting(
        context,
        'trafficStatistics',
        _appSettingToggle(
          title: (l) => l.trafficUsage,
          select: (state) => state.trafficStatistics,
          update: (state, value) => state.copyWith(trafficStatistics: value),
        ),
      ),
      locateSetting(context, 'findProcessMode', const FindProcessItem()),
      locateSetting(
        context,
        'closeConnections',
        _appSettingToggle(
          title: (l) => l.autoCloseConnections,
          select: (state) => state.closeConnections,
          update: (state, value) => state.copyWith(closeConnections: value),
        ),
      ),
      locateSetting(
        context,
        'onlyStatisticsProxy',
        _appSettingToggle(
          title: (l) => l.onlyStatisticsProxy,
          select: (state) => state.onlyStatisticsProxy,
          update: (state, value) => state.copyWith(onlyStatisticsProxy: value),
        ),
      ),
    ];
  }

  List<Widget> _requestItems(BuildContext context) {
    return [
      locateSetting(context, 'globalUa', const UaItem()),
      locateSetting(
        context,
        'checkCertificate',
        _appSettingToggle(
          title: (l) => l.checkCertificate,
          select: (state) => state.checkCertificate,
          update: (state, value) => state.copyWith(checkCertificate: value),
        ),
      ),
    ];
  }

  List<Widget> _coreItems(BuildContext context) {
    return [
      locateSetting(context, 'hosts', const HostsItem(key: ValueKey(#hosts))),
      locateSetting(
        context,
        'appendSystemDns',
        ConfigToggleItem(
          key: const ValueKey(#appendSystemDns),
          title: (l) => l.appendSystemDns,
          selector: networkSettingProvider.select(
            (state) => state.appendSystemDns,
          ),
          onChanged: (ref, value) => ref
              .read(networkSettingProvider.notifier)
              .update((state) => state.copyWith(appendSystemDns: value)),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context, ref) {
    final appLocalizations = context.appLocalizations;
    final authentication = ref.watch(
      networkSettingProvider.select((state) => state.authentication.enable),
    );
    final externalController = ref.watch(
      patchClashConfigProvider.select(
        (state) => state.externalController == ExternalControllerStatus.open,
      ),
    );
    final isCustomInterfaceName = ref.watch(
      patchClashConfigProvider.select(
        (state) => state.interfaceNameMode == InterfaceNameMode.custom,
      ),
    );
    return Column(
      children: [
        generateSection(
          title: appLocalizations.portsAndConnections,
          items: _inboundItems(context, externalController: externalController),
          footer: [
            appLocalizations.externalControllerDesc,
            if (externalController) appLocalizations.externalControllerCorsDesc,
          ].join('\n'),
        ),
        locateSetting(
          context,
          'behavior',
          generateSection(
            title: appLocalizations.behaviorAndPrivacy,
            items: [
              ..._requestItems(context),
              if (system.isDesktop) ...[
                locateSetting(
                  context,
                  'interfaceNameMode',
                  const InterfaceNameModeItem(),
                ),
                if (isCustomInterfaceName)
                  locateSetting(
                    context,
                    'interfaceName',
                    const InterfaceNameItem(),
                  ),
                ...locatedRows(
                  context,
                  [
                    'disableKeepAlive',
                    'keepAliveIdle',
                    'keepAliveInterval',
                    if (system.isLinux) 'routingMark',
                  ],
                  outboundItems(
                    isDesktop: system.isDesktop,
                    isLinux: system.isLinux,
                  ),
                ),
              ],
              ..._connectionItems(context),
            ],
            footer: appLocalizations.checkCertificateDesc,
          ),
        ),
        OverrideSection(
          title: appLocalizations.core,
          spec: generalOverrideSpec,
        ),
        locateSetting(
          context,
          'hostsAndAuth',
          generateSection(
            title: appLocalizations.hostsAndAuth,
            items: [
              ..._coreItems(context),
              locateSetting(
                context,
                'authentication.enable',
                const AuthenticationItem(),
              ),
              if (authentication) ...[
                locateSetting(
                  context,
                  'authentication.username',
                  const AuthenticationAccountItem(),
                ),
                locateSetting(
                  context,
                  'authentication.password',
                  const AuthenticationPasswordItem(),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
