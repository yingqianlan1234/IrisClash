import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/config/dns.dart';
import 'package:fl_clash/views/config/general.dart';
import 'package:fl_clash/views/config/scripts.dart';
import 'package:fl_clash/views/navigation.dart';
import 'package:fl_clash/views/profiles/profiles.dart';
import 'package:fl_clash/views/rule_management.dart';
import 'package:fl_clash/views/settings_location.dart';
import 'package:fl_clash/views/tools.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/glyph_finders.dart';
import '../helpers/mitm_fakes.dart';
import '../helpers/test_app.dart';
import '../helpers/test_database_providers.dart';
import '../helpers/test_profiles.dart';

const _profile = Profile(
  id: 1,
  type: ProfileType.url,
  label: 'private-label',
  url: 'https://private-url.invalid',
  ageSecretKey: 'private-secret',
  autoUpdateDuration: Duration.zero,
);

Future<ProviderContainer> _open(
  WidgetTester tester, {
  Size size = const Size(390, 730),
  double keyboardHeight = 0,
  SettingsRequest? request,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  if (keyboardHeight > 0) {
    tester.view.viewInsets = FakeViewPadding(bottom: keyboardHeight);
    addTearDown(tester.view.resetViewInsets);
  }
  final container = ProviderContainer(
    overrides: [
      noMitmCertificate,
      navigationItemsStateProvider.overrideWithValue(
        NavigationItemsState(value: navigation.getItems()),
      ),
      profilesProvider.overrideWith(() => TestProfiles([_profile])),
      currentProfileIdProvider.overrideWithBuild((_, _) => 1),
      scriptsProvider.overrideWith(TestScripts.new),
      globalRulesProvider.overrideWith(TestGlobalRules.new),
      iconSetsProvider.overrideWith(TestIconSets.new),
      clashProvidersProvider.overrideWith(TestClashProviders.new),
      mitmModulesProvider.overrideWith(TestMitmModules.new),
    ],
  );
  addTearDown(container.dispose);
  globalState.container = container;
  container.read(viewSizeProvider.notifier).value = size;
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: TestApp(
        child:
            request?.wrap(const ToolsView(locateOnly: true)) ??
            const ToolsView(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (request != null) return container;
  await tester.tap(find.byGlyph(AppGlyphs.search).first);
  await tester.pumpAndSettle();
  return container;
}

Future<void> _query(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(EditableText), text);
  await tester.pumpAndSettle();
}

Finder _result(String id) => find.byKey(ValueKey(id));

void main() {
  testWidgets('locating profiles highlights only the section heading', (
    tester,
  ) async {
    final request = SettingsRequest('profiles', 'Profile settings', () => true);
    await _open(tester, size: const Size(1024, 1200), request: request);
    final highlight = find.byWidgetPredicate(
      (w) =>
          w is Semantics &&
          w.properties.liveRegion == true &&
          w.properties.label == request.label,
    );
    final l = currentAppLocalizations;
    expect(
      find.descendant(of: highlight, matching: find.text(l.taskProfiles)),
      findsOneWidget,
    );
    for (final title in [l.profileManagement, l.ruleManagement]) {
      expect(find.text(title), findsOneWidget);
      expect(
        find.descendant(of: highlight, matching: find.text(title)),
        findsNothing,
      );
    }
    await tester.pump(const Duration(seconds: 2));
    expect(highlight, findsNothing);
  });

  testWidgets(
    'advanced DNS locates unselected row without writing config and returns to search',
    (tester) async {
      final container = await _open(tester);
      final before = container.read(patchClashConfigProvider);
      expect(
        before.dnsOverrideKeys,
        isNot(contains(DnsOverrideKey.fakeIpFilter)),
      );
      await _query(tester, 'fake-ip-filter');
      await tester.tap(_result('dns.fake-ip-filter'));
      await tester.pumpAndSettle();
      expect(find.byType(DnsView), findsOneWidget);
      expect(
        find.text(currentAppLocalizations.fakeipFilter).hitTestable(),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.properties.liveRegion == true &&
              w.properties.label?.contains(
                    currentAppLocalizations.fakeipFilter,
                  ) ==
                  true,
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_result('dns.fake-ip-filter').hitTestable(), findsOneWidget);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        'fake-ip-filter',
      );
      expect(container.read(patchClashConfigProvider), before);
    },
  );

  testWidgets(
    'prerequisite field redirects to its switch without auto-enabling',
    (tester) async {
      final container = await _open(tester);
      final before = container.read(networkSettingProvider);
      expect(before.authentication.enable, isFalse);
      await _query(tester, 'authentication.password');
      expect(
        find.textContaining(currentAppLocalizations.searchRequires),
        findsOneWidget,
      );
      await tester.tap(_result('core.authentication.password'));
      await tester.pumpAndSettle();
      expect(find.byType(GeneralView), findsOneWidget);
      expect(
        find.text(currentAppLocalizations.authentication).hitTestable(),
        findsOneWidget,
      );
      expect(container.read(networkSettingProvider), before);
      await tester.pump(const Duration(seconds: 2));
    },
  );

  testWidgets('cross-tab search opens scripts tab directly', (tester) async {
    await _open(tester);
    await _query(tester, 'scripts.scripts');
    await tester.tap(_result('scripts.scripts'));
    await tester.pumpAndSettle();
    expect(find.byType(RuleManagementView), findsOneWidget);
    expect(find.byType(ScriptsView), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets(
    'profile template excludes inapplicable objects without switching profiles',
    (tester) async {
      final container = await _open(tester);
      await _query(tester, 'nameserver');
      expect(_result('dns.nameserver').hitTestable(), findsOneWidget);
      await tester.tap(_result('profileDns.nameserver'));
      await tester.pumpAndSettle();
      expect(find.byType(ProfilesView), findsOneWidget);
      expect(
        find.text(currentAppLocalizations.nullProfileDesc),
        findsOneWidget,
      );
      expect(find.text(currentAppLocalizations.addProfile), findsOneWidget);
      expect(find.byType(DnsView), findsNothing);
      expect(container.read(currentProfileIdProvider), 1);
      expect(container.read(profilesProvider), [_profile]);
    },
  );

  testWidgets(
    'private values never produce hits and rapid edits retain only the last query',
    (tester) async {
      final container = await _open(tester);
      container
          .read(patchClashConfigProvider.notifier)
          .update(
            (s) => s.copyWith(
              secret: 'private-controller-secret',
              hosts: const {'private-host.invalid': '127.0.0.1'},
            ),
          );
      container
          .read(networkSettingProvider.notifier)
          .update(
            (s) => s.copyWith(
              authentication: s.authentication.copyWith(
                enable: true,
                username: 'private-user',
                password: 'private-password-value',
              ),
            ),
          );
      final beforeApp = container.read(appSettingProvider);
      final beforePatch = container.read(patchClashConfigProvider);
      final beforeNetwork = container.read(networkSettingProvider);
      for (final value in [
        _profile.label,
        _profile.url,
        _profile.ageSecretKey,
        'private-controller-secret',
        'private-host.invalid',
        'private-user',
        'private-password-value',
      ]) {
        await _query(tester, value);
        expect(
          find.text(currentAppLocalizations.noSearchResults),
          findsOneWidget,
        );
      }
      await tester.enterText(find.byType(EditableText), 'nameserver');
      await _query(tester, 'ageSecretKey');
      expect(_result('edit.ageSecretKey'), findsOneWidget);
      expect(_result('dns.nameserver'), findsNothing);
      expect(find.textContaining('private-'), findsNothing);
      await _query(tester, '');
      expect(find.text(currentAppLocalizations.taskProfiles), findsOneWidget);
      expect(container.read(appSettingProvider), beforeApp);
      expect(container.read(patchClashConfigProvider), beforePatch);
      expect(container.read(networkSettingProvider), beforeNetwork);
    },
  );

  testWidgets(
    'open search preserves its query and replaces scoped labels on locale change',
    (tester) async {
      final container = await _open(tester);
      await _query(tester, 'nameserver');
      expect(find.text('Nameserver · Global overrides'), findsOneWidget);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TestApp(locale: Locale('zh'), child: ToolsView()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Nameserver · 全局覆写'), findsOneWidget);
      expect(find.text('Nameserver · 仅此配置'), findsOneWidget);
      expect(find.text('Nameserver · Global overrides'), findsNothing);
    },
  );

  testWidgets('developer search responds immediately to revocation', (
    tester,
  ) async {
    final container = await _open(tester);
    globalState.appEnv = 'dev';
    void enable(bool enabled) => container
        .read(appSettingProvider.notifier)
        .update((s) => s.copyWith(developerMode: enabled));
    enable(true);
    await _query(tester, 'developerMode');
    expect(_result('developer.developerMode').hitTestable(), findsOneWidget);
    enable(false);
    await tester.pumpAndSettle();
    expect(_result('developer.developerMode'), findsNothing);
    expect(find.text(currentAppLocalizations.noSearchResults), findsOneWidget);
  });

  testWidgets('narrow window with keyboard inset opens target cleanly', (
    tester,
  ) async {
    await _open(tester, size: const Size(360, 640), keyboardHeight: 260);
    await _query(tester, 'dns.nameserver');
    expect(_result('dns.nameserver').hitTestable(), findsOneWidget);
    await tester.tap(_result('dns.nameserver'));
    await tester.pumpAndSettle();
    expect(find.byType(DnsView), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('cancelled request cannot announce or claim keyboard focus', (
    tester,
  ) async {
    final request = SettingsRequest('target', 'Cancelled', () => false);
    await tester.pumpWidget(
      TestApp(
        child: request.wrap(
          Builder(
            builder: (context) =>
                locateSetting(context, 'target', const Text('Target')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(Focus.of(tester.element(find.text('Target'))).hasFocus, isFalse);
    expect(find.bySemanticsLabel('Cancelled'), findsNothing);
  });

  testWidgets('lazy target is built and focused with motion disabled', (
    tester,
  ) async {
    var current = true;
    final request = SettingsRequest('row.60', 'Target', () => current);
    var built = 0;
    await tester.pumpWidget(
      TestApp(
        child: MediaQuery(
          data: const MediaQueryData(
            size: Size(800, 600),
            disableAnimations: true,
          ),
          child: request.wrap(
            ListView.builder(
              itemCount: 500,
              itemExtent: 60,
              itemBuilder: (context, i) {
                built++;
                final row = Text('row.$i');
                if (i == 0) {
                  return SettingsSeek(child: row);
                }
                return locateSetting(context, 'row.$i', row);
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('row.60').hitTestable(), findsOneWidget);
    expect(Focus.of(tester.element(find.text('row.60'))).hasFocus, isTrue);
    expect(built, lessThan(100));
    current = false;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
