import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/views/profiles/custom/group_options.dart';
import 'package:fl_clash/views/settings_targets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

List<SettingsTarget> _index({
  String language = 'zh',
  TargetPlatform platform = TargetPlatform.linux,
  bool developer = false,
  bool allowed = false,
}) => settingsTargets(lookupAppLocalizations(Locale(language)), (
  platform: platform,
  developer: developer,
  crash: allowed,
  download: allowed,
  congestion: true,
  tv: false,
  authentication: allowed,
  controller: allowed,
  pac: allowed,
  customInterface: allowed,
  ipv6: allowed,
  traffic: allowed,
  geo: allowed,
  decryption: allowed,
  dav: allowed,
  tailnet: allowed,
  appAccess: allowed,
  textScale: allowed,
));

void main() {
  for (final platform in [
    TargetPlatform.android,
    TargetPlatform.linux,
    TargetPlatform.macOS,
    TargetPlatform.windows,
  ]) {
    test('stable unique paths and platform gates on $platform', () {
      final reference = _index(
        platform: platform,
        developer: true,
        allowed: true,
      );
      final ids = reference.map((t) => t.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
      for (final language in ['zh', 'en', 'fr', 'ja', 'ko', 'es', 'ru']) {
        final items = _index(
          language: language,
          platform: platform,
          developer: true,
          allowed: true,
        );
        expect(items.map((t) => t.id), orderedEquals(ids));
        for (final t in items) {
          expect(
            [t.title, t.scope, t.anchor, ...t.parents],
            everyElement(isNotEmpty),
            reason: t.id,
          );
          expect(t.label, contains(' · '));
        }
        final l = lookupAppLocalizations(Locale(language));
        expect(
          searchSettings(items, l.searchPlugin).map((t) => t.id),
          contains('capture.modules'),
        );
        expect(
          searchSettings(items, l.searchNight).map((t) => t.id),
          contains('home.themeMode'),
        );
      }
      final android = platform == TargetPlatform.android;
      final windows = platform == TargetPlatform.windows;
      final linux = platform == TargetPlatform.linux;
      final mac = platform == TargetPlatform.macOS;
      expect(ids.contains('access.access'), android);
      expect(ids.contains('home.vpn.enable'), android);
      expect(ids.contains('home.tun.enable'), !android);
      expect(ids.contains('hotkeys.hotkeys'), !android);
      expect(ids.contains('network.loopback'), windows);
      expect(ids.contains('core.routingMark'), linux);
      expect(ids.contains('startup.showTrayTitle'), mac);
      expect(ids.contains('appearance.sidebarBlur'), mac || windows);
      expect(ids.contains('ports.redirPort'), !windows);
      expect(ids.contains('ports.tproxyPort'), linux || android);
    });
  }

  test('inventory keys remain addressable in each applicable editor', () {
    final items = _index();
    void covers(SettingsPage page, Iterable<String> keys) {
      final found = items.where((t) => t.page == page).map((t) => t.field);
      for (final key in keys) {
        expect(
          found.where((f) => f == key),
          hasLength(1),
          reason: '$page.$key',
        );
      }
    }

    covers(
      SettingsPage.dns,
      DnsOverrideKey.normalProfileKeys.map((k) => k.path),
    );
    covers(SettingsPage.profileDns, DnsOverrideKey.values.map((k) => k.path));
    covers(SettingsPage.ntp, NtpOverrideKey.values.map((k) => k.path));
    covers(SettingsPage.sniffer, SnifferOverrideKey.values.map((k) => k.path));
    for (final page in [SettingsPage.network, SettingsPage.profileTun]) {
      covers(page, TunOverrideKey.values.map((k) => k.path));
    }
    covers(SettingsPage.core, GeneralOverrideKey.values.map((k) => k.path));
    covers(SettingsPage.groups, ProxyGroupOption.values.map((k) => k.name));
    covers(SettingsPage.proxy, ProxyField.values.map((k) => k.name));
    covers(SettingsPage.module, MitmList.values.map((k) => k.key));
    covers(SettingsPage.hotkeys, HotAction.values.map((k) => k.name));
  });

  test('legacy names and proposal aliases resolve across scopes', () {
    final items = _index(platform: TargetPlatform.android);
    for (final entry in {
      'capture.modules': ['插件', '模块', 'MITM', 'HTTP 抓包'],
      'access.access': ['分应用', '访问控制', '黑名单', '白名单', 'App'],
      'dns.nameserver': ['nameserver', 'DNS', '解析', '服务器'],
      'profileDns.nameserver': ['nameserver', 'DNS', '解析', '服务器'],
      'dns.fake-ip-filter': ['fakeip', 'FAKE_ip', ' fake - Ip  filter '],
      'core.hosts': ['Hosts', '域名映射'],
      'core.appendSystemDns': ['追加系统 DNS'],
      'rules.rules': ['规则', '分流', '附加规则', 'rule', '资源', '配置资源'],
      'about.checkUpdate': ['升级', '版本', '更新'],
      'home.themeMode': ['夜间', '浅色', '深色', 'light', 'dark'],
      'assistant.assistant': ['问 AI', 'AI', '排错', '诊断'],
      'logs.diagnostics': ['问 AI', 'AI', '排错', '诊断'],
      'home.allowLan': ['安全', '局域网'],
      'home.externalController': ['外部控制器'],
      'home.mitm.enable': ['HTTPS 解密'],
      'core.globalUa': ['UA'],
      'core.externalControllerCors': ['CORS'],
      'network.mtu': ['MTU'],
      'network.bypassDomain': ['绕过'],
      'network.routeAddress': ['路由'],
      'backup.backup': ['WebDAV', '备份', '恢复'],
      'profiles.import': ['导入'],
      'backup.localBackup': ['导出'],
      'proxy.plugin': ['插件'],
    }.entries) {
      for (final alias in entry.value) {
        expect(
          searchSettings(items, alias).map((t) => t.id),
          contains(entry.key),
          reason: '$alias -> ${entry.key}',
        );
      }
    }
    final hits = searchSettings([...items, ...items], ' name_server ');
    expect(
      hits.take(2).map((t) => t.id),
      unorderedEquals(['dns.nameserver', 'profileDns.nameserver']),
    );
    expect(hits.take(2).map((t) => t.scope), unorderedEquals(['全局覆写', '仅此配置']));
    expect(hits.map((t) => t.id).toSet(), hasLength(hits.length));
    expect(searchSettings(items, '  '), isEmpty);
  });

  test(
    'privilege revocation and prerequisites rebuild without retaining aliases',
    () {
      final locked = _index(allowed: true);
      expect(locked.where((t) => t.page == SettingsPage.developer), isEmpty);
      final restricted = _index(developer: true);
      expect(restricted.map((t) => t.id), isNot(contains('developer.crash')));
      expect(
        restricted.map((t) => t.id),
        isNot(contains('developer.download')),
      );
      final unlocked = _index(developer: true, allowed: true);
      final crash = unlocked.singleWhere((t) => t.id == 'developer.crash');
      expect(searchSettings(locked, crash.title), isEmpty);
      expect(searchSettings(locked, '开发者模式'), isEmpty);

      SettingsTarget target(List<SettingsTarget> items, String id) =>
          items.singleWhere((t) => t.id == id);

      expect(
        target(restricted, 'core.authentication.password').condition,
        isNotNull,
      );
      expect(
        target(restricted, 'core.authentication.password').anchor,
        'authentication.enable',
      );
      expect(
        target(unlocked, 'core.authentication.password').condition,
        isNull,
      );
      expect(
        target(unlocked, 'core.authentication.password').anchor,
        'authentication.password',
      );
      expect(target(restricted, 'backup.WebDAV.password').anchor, 'bind');
      expect(
        target(restricted, 'backup.WebDAV.password').expand,
        contains('remote'),
      );
      expect(
        target(unlocked, 'dns.fake-ip-filter').expand,
        contains('advancedDns'),
      );
    },
  );
}
