import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/mitm_network.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/form/form.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/pages/editor.dart';
import 'package:fl_clash/providers/mitm.dart';
import 'package:fl_clash/providers/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/config/iris_config_canvas.dart';
import 'package:fl_clash/views/config/override.dart';
import 'package:fl_clash/views/config/profile_scope.dart';
import 'package:fl_clash/views/settings_location.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

extension on DnsOverrideKey {
  String label(AppLocalizations l) => switch (this) {
    DnsOverrideKey.enable => l.status,
    DnsOverrideKey.listen => l.listen,
    DnsOverrideKey.listenRoutingMark => l.listenRoutingMark,
    DnsOverrideKey.useHosts => l.useHosts,
    DnsOverrideKey.useSystemHosts => l.useSystemHosts,
    DnsOverrideKey.ipv6 => 'IPv6',
    DnsOverrideKey.ipv6Timeout => l.ipv6Timeout,
    DnsOverrideKey.respectRules => l.respectRules,
    DnsOverrideKey.preferH3 => 'Prefer H3',
    DnsOverrideKey.cacheAlgorithm => l.cacheAlgorithm,
    DnsOverrideKey.cacheMaxSize => l.cacheMaxSize,
    DnsOverrideKey.enhancedMode => l.dnsMode,
    DnsOverrideKey.fakeIpRange => l.fakeipRange,
    DnsOverrideKey.fakeIpRange6 => l.fakeipRange6,
    DnsOverrideKey.fakeIpFilter => l.fakeipFilter,
    DnsOverrideKey.fakeIpFilterMode => l.fakeipFilterMode,
    DnsOverrideKey.fakeIpTtl => l.fakeipTtl,
    DnsOverrideKey.defaultNameserver => 'Default Nameserver',
    DnsOverrideKey.nameserverPolicy => 'Nameserver Policy',
    DnsOverrideKey.nameserver => 'Nameserver',
    DnsOverrideKey.fallback => 'Fallback',
    DnsOverrideKey.fallbackLazyQuery => 'Fallback Lazy Query',
    DnsOverrideKey.proxyServerNameserver => 'Proxy Server Nameserver',
    DnsOverrideKey.proxyServerNameserverPolicy =>
      'Proxy Server Nameserver Policy',
    DnsOverrideKey.directNameserver => 'Direct Nameserver',
    DnsOverrideKey.directNameserverFollowPolicy =>
      'Direct Nameserver Follow Policy',
    DnsOverrideKey.fallbackFilterGeoip => 'GeoIP',
    DnsOverrideKey.fallbackFilterGeoipCode => 'GeoIP Code',
    DnsOverrideKey.fallbackFilterGeosite => 'GeoSite',
    DnsOverrideKey.fallbackFilterIpcidr => 'IP-CIDR',
    DnsOverrideKey.fallbackFilterDomain => l.domain,
  };

  ConfigLabel? get description => switch (this) {
    DnsOverrideKey.enable => (l) => l.statusDesc,
    DnsOverrideKey.listenRoutingMark => (l) => l.listenRoutingMarkDesc,
    DnsOverrideKey.respectRules => (l) => l.respectRulesDesc,
    _ => null,
  };

  String section(AppLocalizations l) => switch (this) {
    DnsOverrideKey.enable ||
    DnsOverrideKey.listen ||
    DnsOverrideKey.listenRoutingMark ||
    DnsOverrideKey.useHosts ||
    DnsOverrideKey.useSystemHosts ||
    DnsOverrideKey.ipv6 ||
    DnsOverrideKey.ipv6Timeout ||
    DnsOverrideKey.respectRules ||
    DnsOverrideKey.preferH3 ||
    DnsOverrideKey.cacheAlgorithm ||
    DnsOverrideKey.cacheMaxSize ||
    DnsOverrideKey.enhancedMode => l.options,
    DnsOverrideKey.fakeIpRange ||
    DnsOverrideKey.fakeIpRange6 ||
    DnsOverrideKey.fakeIpFilter ||
    DnsOverrideKey.fakeIpFilterMode ||
    DnsOverrideKey.fakeIpTtl => 'Fake-IP',
    DnsOverrideKey.defaultNameserver ||
    DnsOverrideKey.nameserverPolicy ||
    DnsOverrideKey.nameserver ||
    DnsOverrideKey.fallback ||
    DnsOverrideKey.fallbackLazyQuery ||
    DnsOverrideKey.proxyServerNameserver ||
    DnsOverrideKey.proxyServerNameserverPolicy ||
    DnsOverrideKey.directNameserver ||
    DnsOverrideKey.directNameserverFollowPolicy => 'Nameserver',
    DnsOverrideKey.fallbackFilterGeoip ||
    DnsOverrideKey.fallbackFilterGeoipCode ||
    DnsOverrideKey.fallbackFilterGeosite ||
    DnsOverrideKey.fallbackFilterIpcidr ||
    DnsOverrideKey.fallbackFilterDomain => l.fallbackFilter,
  };
}

// mihomo reports `hosts` in connection metadata but rejects it as an
// enhanced-mode.
const _enhancedModes = [DnsMode.normal, DnsMode.fakeIp, DnsMode.redirHost];

String _enhancedModeValue(DnsMode mode) => switch (mode) {
  DnsMode.normal => 'normal',
  DnsMode.fakeIp => 'fake-ip',
  DnsMode.redirHost => 'redir-host',
  DnsMode.hosts => 'hosts',
};

typedef _DnsState = OverrideState<DnsOverrideKey, Dns>;

_DnsState _patchDns(PatchClashConfig config) =>
    (model: config.dns, keys: config.dnsOverrideKeys);

PatchClashConfig _setPatchDns(PatchClashConfig config, _DnsState state) =>
    config.copyWith(dns: state.model, dnsOverrideKeys: state.keys);

_DnsState _profileDns(ProfileOverrides overrides) =>
    (model: overrides.dns, keys: overrides.dnsOverrideKeys);

ProfileOverrides _setProfileDns(ProfileOverrides overrides, _DnsState state) =>
    overrides.copyWith(dns: state.model, dnsOverrideKeys: state.keys);

String _patchDnsDescription(AppLocalizations l) => l.dnsOverrideDesc;

const _mitmKeys = {
  DnsOverrideKey.nameserver: MitmNetworkKey.nameserver,
  DnsOverrideKey.defaultNameserver: MitmNetworkKey.defaultNameserver,
  DnsOverrideKey.fakeIpFilter: MitmNetworkKey.fakeIpFilter,
};

const _globalDns = _DnsOverrideSpec(
  PatchOverrideTarget(
    get: _patchDns,
    set: _setPatchDns,
    description: _patchDnsDescription,
  ),
  keys: DnsOverrideKey.normalProfileKeys,
);

class DnsView extends OverrideView<DnsOverrideKey, Dns> {
  const DnsView({super.key})
    : super(spec: _globalDns, body: const _GlobalDnsList());

  DnsView.profile(int profileId, {super.key})
    : super(
        header: ProfileScopeHeader(profileId),
        spec: _ProfileDnsOverrideSpec(
          ProfileOverrideTarget(
            profileId,
            get: _profileDns,
            set: _setProfileDns,
            issues: customProfileIssuesProvider(
              profileId,
            ).select((state) => state.dns),
          ),
        ),
      );
}

class _DnsOverrideSpec extends OverrideSpec<DnsOverrideKey, Dns> {
  const _DnsOverrideSpec(this.target, {this.keys});

  @override
  final OverrideTarget<DnsOverrideKey, Dns> target;

  final Set<DnsOverrideKey>? keys;

  @override
  String title(AppLocalizations l) =>
      keys == null ? l.profileDnsTitle : l.globalDnsTitle;

  @override
  List<DnsOverrideKey> get values =>
      keys == null ? DnsOverrideKey.values : [...?keys];

  @override
  NullStatusIllustration get illustration => NullStatusIllustration.dns;

  @override
  Dns get defaults => defaultDns;

  @override
  String sectionOf(DnsOverrideKey key, AppLocalizations l) {
    if (keys == null) return key.section(l);
    return switch (key) {
      DnsOverrideKey.listen ||
      DnsOverrideKey.useHosts ||
      DnsOverrideKey.useSystemHosts ||
      DnsOverrideKey.ipv6 => l.dnsListening,
      DnsOverrideKey.respectRules ||
      DnsOverrideKey.preferH3 ||
      DnsOverrideKey.cacheAlgorithm => l.dnsResolution,
      DnsOverrideKey.enhancedMode ||
      DnsOverrideKey.fakeIpFilter ||
      DnsOverrideKey.fakeIpFilterMode => l.dnsEnhanced,
      _ => l.overrideDnsServers,
    };
  }

  @override
  String label(DnsOverrideKey key, AppLocalizations l) => key.label(l);

  @override
  List<String> notesOf(
    WidgetRef ref,
    Iterable<DnsOverrideKey> keys,
    AppLocalizations l,
  ) {
    final takeover = ref.watch(mitmTakeoverProvider).value;
    if (takeover == null) {
      return const [];
    }
    final policy = keys.contains(DnsOverrideKey.nameserverPolicy)
        ? ref.watch(target.selectModel((dns) => dns.nameserverPolicy))
        : const <String, String>{};
    return [
      for (final key in keys)
        if (takeover.keys[_mitmKeys[key]] case final module?)
          '${key.label(l)}: ${l.mitmChangeReplacedBy(module)}',
      for (final MapEntry(key: domain, value: module)
          in takeover.nameserverPolicy.entries)
        if (policy.containsKey(domain))
          '$domain: ${l.mitmChangeReplacedBy(module)}',
    ];
  }

  @override
  ConfigLabel? description(DnsOverrideKey key) => key.description;

  @override
  OverrideField<Dns> fieldOf(DnsOverrideKey key) => switch (key) {
    DnsOverrideKey.enable => ToggleOverrideField(
      (dns) => dns.enable,
      (dns, value) => dns.copyWith(enable: value),
    ),
    DnsOverrideKey.listen => TextOverrideField(
      (dns) => dns.listen,
      (dns, value) => dns.copyWith(listen: value),
      maxLength: TextInputLimits.dnsListen,
      validator: validateListenAddress,
    ),
    DnsOverrideKey.listenRoutingMark => NumberOverrideField(
      (dns) => dns.listenRoutingMark,
      (dns, value) => dns.copyWith(listenRoutingMark: value),
    ),
    DnsOverrideKey.useHosts => ToggleOverrideField(
      (dns) => dns.useHosts,
      (dns, value) => dns.copyWith(useHosts: value),
    ),
    DnsOverrideKey.useSystemHosts => ToggleOverrideField(
      (dns) => dns.useSystemHosts,
      (dns, value) => dns.copyWith(useSystemHosts: value),
    ),
    DnsOverrideKey.ipv6 => ToggleOverrideField(
      (dns) => dns.ipv6,
      (dns, value) => dns.copyWith(ipv6: value),
    ),
    DnsOverrideKey.ipv6Timeout => NumberOverrideField(
      (dns) => dns.ipv6Timeout,
      (dns, value) => dns.copyWith(ipv6Timeout: value),
    ),
    DnsOverrideKey.respectRules => ToggleOverrideField(
      (dns) => dns.respectRules,
      (dns, value) => dns.copyWith(respectRules: value),
    ),
    DnsOverrideKey.preferH3 => ToggleOverrideField(
      (dns) => dns.preferH3,
      (dns, value) => dns.copyWith(preferH3: value),
    ),
    DnsOverrideKey.cacheAlgorithm => OptionsOverrideField(
      DnsCacheAlgorithm.values,
      (dns) => dns.cacheAlgorithm,
      (dns, value) => dns.copyWith(cacheAlgorithm: value),
    ),
    DnsOverrideKey.cacheMaxSize => NumberOverrideField(
      (dns) => dns.cacheMaxSize,
      (dns, value) => dns.copyWith(cacheMaxSize: value),
    ),
    DnsOverrideKey.enhancedMode => OptionsOverrideField(
      _enhancedModes,
      (dns) => dns.enhancedMode,
      (dns, value) => dns.copyWith(enhancedMode: value),
      labelOf: _enhancedModeValue,
    ),
    DnsOverrideKey.fakeIpRange => TextOverrideField(
      (dns) => dns.fakeIpRange,
      (dns, value) => dns.copyWith(fakeIpRange: value),
      maxLength: TextInputLimits.cidr,
      validator: validateCidr,
    ),
    DnsOverrideKey.fakeIpRange6 => TextOverrideField(
      (dns) => dns.fakeIpRange6,
      (dns, value) => dns.copyWith(fakeIpRange6: value),
      maxLength: TextInputLimits.cidr,
      validator: validateCidr,
    ),
    DnsOverrideKey.fakeIpFilter => ListOverrideField(
      (dns) => dns.fakeIpFilter,
      (dns, value) => dns.copyWith(fakeIpFilter: value),
      itemMaxLength: TextInputLimits.domain,
      description: (l) => l.fakeipFilterDesc,
    ),
    DnsOverrideKey.fakeIpFilterMode => OptionsOverrideField(
      FakeIpFilterMode.values,
      (dns) => dns.fakeIpFilterMode,
      (dns, value) => dns.copyWith(fakeIpFilterMode: value),
    ),
    DnsOverrideKey.fakeIpTtl => NumberOverrideField(
      (dns) => dns.fakeIpTtl,
      (dns, value) => dns.copyWith(fakeIpTtl: value),
    ),
    DnsOverrideKey.defaultNameserver => ListOverrideField(
      (dns) => dns.defaultNameserver,
      (dns, value) => dns.copyWith(defaultNameserver: value),
      itemMaxLength: TextInputLimits.dnsServer,
      description: (l) => l.defaultNameserverDesc,
    ),
    DnsOverrideKey.nameserverPolicy => _PolicyField(
      (dns) => dns.nameserverPolicy,
      (dns, value) => dns.copyWith(nameserverPolicy: value),
      description: (l) => l.nameserverPolicyDesc,
    ),
    DnsOverrideKey.nameserver => ListOverrideField(
      (dns) => dns.nameserver,
      (dns, value) => dns.copyWith(nameserver: value),
      itemMaxLength: TextInputLimits.dnsServer,
      description: (l) => l.nameserverDesc,
    ),
    DnsOverrideKey.fallback => ListOverrideField(
      (dns) => dns.fallback,
      (dns, value) => dns.copyWith(fallback: value),
      itemMaxLength: TextInputLimits.dnsServer,
      description: (l) => l.fallbackDesc,
    ),
    DnsOverrideKey.fallbackLazyQuery => ToggleOverrideField(
      (dns) => dns.fallbackLazyQuery,
      (dns, value) => dns.copyWith(fallbackLazyQuery: value),
    ),
    DnsOverrideKey.proxyServerNameserver => ListOverrideField(
      (dns) => dns.proxyServerNameserver,
      (dns, value) => dns.copyWith(proxyServerNameserver: value),
      itemMaxLength: TextInputLimits.dnsServer,
      description: (l) => l.proxyServerNameserverDesc,
    ),
    DnsOverrideKey.proxyServerNameserverPolicy => _PolicyField(
      (dns) => dns.proxyServerNameserverPolicy,
      (dns, value) => dns.copyWith(proxyServerNameserverPolicy: value),
      description: (l) => l.proxyServerNameserverPolicyDesc,
    ),
    DnsOverrideKey.directNameserver => ListOverrideField(
      (dns) => dns.directNameserver,
      (dns, value) => dns.copyWith(directNameserver: value),
      itemMaxLength: TextInputLimits.dnsServer,
      description: (l) => l.directNameserverDesc,
    ),
    DnsOverrideKey.directNameserverFollowPolicy => ToggleOverrideField(
      (dns) => dns.directNameserverFollowPolicy,
      (dns, value) => dns.copyWith(directNameserverFollowPolicy: value),
    ),
    DnsOverrideKey.fallbackFilterGeoip => ToggleOverrideField(
      (dns) => dns.fallbackFilter.geoip,
      (dns, value) => dns.copyWith.fallbackFilter(geoip: value),
    ),
    DnsOverrideKey.fallbackFilterGeoipCode => TextOverrideField(
      (dns) => dns.fallbackFilter.geoipCode,
      (dns, value) => dns.copyWith.fallbackFilter(geoipCode: value),
      maxLength: TextInputLimits.geoIpCode,
    ),
    DnsOverrideKey.fallbackFilterGeosite => ListOverrideField(
      (dns) => dns.fallbackFilter.geosite,
      (dns, value) => dns.copyWith.fallbackFilter(geosite: value),
      itemMaxLength: TextInputLimits.geoSite,
      description: (l) => l.fallbackFilterGeositeDesc,
    ),
    DnsOverrideKey.fallbackFilterIpcidr => ListOverrideField(
      (dns) => dns.fallbackFilter.ipcidr,
      (dns, value) => dns.copyWith.fallbackFilter(ipcidr: value),
      itemMaxLength: TextInputLimits.cidr,
      itemValidator: validateCidr,
      description: (l) => l.fallbackFilterIpcidrDesc,
    ),
    DnsOverrideKey.fallbackFilterDomain => ListOverrideField(
      (dns) => dns.fallbackFilter.domain,
      (dns, value) => dns.copyWith.fallbackFilter(domain: value),
      itemMaxLength: TextInputLimits.domain,
      description: (l) => l.fallbackFilterDomainDesc,
    ),
  };
}

class _ProfileDnsOverrideSpec extends _DnsOverrideSpec
    with OverrideQuickEdit<DnsOverrideKey, Dns> {
  const _ProfileDnsOverrideSpec(super.target);

  @override
  String overrideYaml(Dns model, Set<DnsOverrideKey> keys) =>
      model.overrideYaml(keys);

  @override
  _DnsState applyOverrideYaml(Dns model, String content) {
    final result = model.applyOverrideYaml(content);
    return (model: result.dns, keys: result.keys);
  }

  @override
  EditorSchema get schema => EditorSchema.dns;
}

class _PolicyField extends ValueOverrideField<Dns, Map<String, String>> {
  const _PolicyField(super.select, super.update, {required this.description});

  final ConfigLabel description;

  @override
  Widget build(
    OverrideModel<Dns> model, {
    required ConfigLabel title,
    required Widget leading,
  }) {
    return _PolicyItem(
      model: model,
      title: title,
      description: description,
      leading: leading,
      select: select,
      update: update,
    );
  }
}

class _PolicyItem extends ConsumerWidget {
  const _PolicyItem({
    required this.model,
    required this.title,
    required this.description,
    required this.leading,
    required this.select,
    required this.update,
  });

  final OverrideModel<Dns> model;
  final ConfigLabel title;
  final ConfigLabel description;
  final Widget leading;
  final Map<String, String> Function(Dns dns) select;
  final Dns Function(Dns dns, Map<String, String> value) update;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final title = this.title(appLocalizations);
    final policy = ref.watch(model.selectModel(select));
    return ListItem.open(
      leading: leading,
      title: Text(title),
      subtitle: Text(
        policy.isEmpty
            ? appLocalizations.none
            : appLocalizations.itemsCount(policy.length),
      ),
      widget: MapEditView(
        title: title,
        description: description(appLocalizations),
        entries: policy,
        keyMaxLength: TextInputLimits.domain,
        valueMaxLength: TextInputLimits.dnsServer,
        titleBuilder: (item) => Text(item.key),
        subtitleBuilder: (item) => Text(item.value),
      ),
      onChanged: (value) {
        if (value is! Map) {
          return;
        }
        final next = Map<String, String>.from(value);
        if (!mapEquals(next, policy)) {
          model.modelWriter(update)(ref, next);
        }
      },
    );
  }
}

const dnsServerKeys = [
  DnsOverrideKey.defaultNameserver,
  DnsOverrideKey.nameserver,
  DnsOverrideKey.fallback,
  DnsOverrideKey.proxyServerNameserver,
  DnsOverrideKey.directNameserver,
];

class _GlobalDnsList extends ConsumerStatefulWidget {
  const _GlobalDnsList();

  @override
  ConsumerState<_GlobalDnsList> createState() => _GlobalDnsListState();
}

class _GlobalDnsListState extends ConsumerState<_GlobalDnsList> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded =
        SettingsLocation.read(context)?.expand.contains('advancedDns') ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final custom = ref.watch(
      currentProfileProvider.select((p) => p?.type == ProfileType.custom),
    );
    final selection = _globalDns.target.select((state) => state.keys);
    final picked = ref.watch(selection);
    final advanced = _globalDns.values.where(
      (key) => !dnsServerKeys.contains(key),
    );
    ref.listen(selection, (previous, next) {
      if (previous != null &&
          next.difference(previous).any(advanced.contains)) {
        setState(() => _expanded = true);
      }
    });
    final count = advanced.where(picked.contains).length;
    return IrisConfigCanvas(
      children: [
        locateSetting(
          context,
          'dnsOverrideKeys',
          Row(
            children: [
              const GlyphIcon(AppGlyphs.dns),
              Expanded(child: ListFooter(text: l.dnsOverrideDesc)),
              Text(
                l.settingsCount(
                  picked.intersection(DnsOverrideKey.normalProfileKeys).length,
                ),
              ),
            ],
          ),
        ),
        if (custom) ListFooter(text: l.customDnsNotice),
        generateSection(
          title: l.overrideDnsServers,
          items: [
            for (final key in dnsServerKeys)
              locateSetting(
                context,
                key.path,
                _ServerRow(server: key, selected: picked.contains(key)),
              ),
          ],
        ),
        _DnsNotes(keys: dnsServerKeys.where(picked.contains)),
        generateSection(
          items: [
            locateSetting(
              context,
              'advancedDns',
              Semantics(
                expanded: _expanded,
                child: ListItem(
                  title: Text(l.advancedDns),
                  subtitle: Text('${l.overrideEntries} · $count'),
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
        IrisDisclosure(
          open: _expanded,
          child: Builder(
            builder: (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (title, keys) in _globalDns.sectionsOf(
                  l,
                  advanced,
                )) ...[
                  generateSection(
                    title: title,
                    items: [
                      for (final key in keys)
                        if (picked.contains(key))
                          OverrideEntry(
                            key: ValueKey(key),
                            spec: _globalDns,
                            overrideKey: key,
                          )
                        else
                          locateSetting(
                            context,
                            key.path,
                            FormRow(
                              leading: EntryButton.add(
                                onPressed: () =>
                                    addOverrideKey(ref, _globalDns, key),
                              ),
                              title: key.label(l),
                              onPressed: () =>
                                  addOverrideKey(ref, _globalDns, key),
                            ),
                          ),
                    ],
                  ),
                  _DnsNotes(keys: keys.where(picked.contains)),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DnsNotes extends ConsumerWidget {
  const _DnsNotes({required this.keys});

  final Iterable<DnsOverrideKey> keys;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final text = [
      ?_globalDns.footerOf(keys, l),
      ..._globalDns.notesOf(ref, keys, l),
    ].join('\n');
    return text.isEmpty ? const SizedBox.shrink() : ListFooter(text: text);
  }
}

class _ServerRow extends ConsumerWidget {
  const _ServerRow({required this.server, required this.selected});

  final DnsOverrideKey server;
  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final field = _globalDns.fieldOf(server) as ListOverrideField<Dns>;
    final target = _globalDns.target;
    return ConfigListEditItem(
      title: server.label,
      subtitle: selected ? null : (l) => l.notOverridden,
      description: field.description,
      itemMaxLength: field.itemMaxLength,
      itemValidator: field.itemValidator,
      selector: target.select(
        (state) => field.select(
          state.keys.contains(server) ? state.model : _globalDns.defaults,
        ),
      ),
      onChanged: (ref, value) => target.update(
        ref,
        (state) => (
          model: field.update(state.model, value),
          keys: {...state.keys, server},
        ),
      ),
      leading: Semantics(
        label: server.label(context.appLocalizations),
        child: Switch(
          value: selected,
          onChanged: (enabled) {
            if (enabled) {
              addOverrideKey(ref, _globalDns, server);
            } else {
              target.update(
                ref,
                (state) => _globalDns.withoutKeys(state, {server}),
              );
            }
          },
        ),
      ),
    );
  }
}
