import 'package:fl_clash/common/app_localizations.dart';
import 'package:fl_clash/common/app_ports.dart';
import 'package:fl_clash/common/app_update.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/pages/home.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/about.dart';
import 'package:fl_clash/views/access.dart';
import 'package:fl_clash/views/config/dns.dart';
import 'package:fl_clash/views/config/mitm_modules.dart';
import 'package:fl_clash/views/connection/assistant.dart';
import 'package:fl_clash/views/navigation.dart';
import 'package:fl_clash/views/rule_management.dart';
import 'package:fl_clash/views/tools.dart';
import 'package:fl_clash/widgets/widgets.dart' show ThemeMode;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../helpers/glyph_finders.dart';
import '../helpers/mitm_fakes.dart';
import '../helpers/preferences.dart';
import '../helpers/test_app.dart';
import '../helpers/test_database_providers.dart';
import '../helpers/test_profiles.dart';

Finder _glyph(Glyph glyph) => find.byGlyph(glyph);

class _Checks extends UpdateAction {
  int calls = 0;
  @override
  Future<UpdateCheckOutcome> checkUpdate({bool user = false}) async {
    expect(user, isTrue);
    calls++;
    return UpdateCheckOutcome.settled;
  }
}

class _Apps extends SystemAction {
  @override
  Future<List<Package>> getPackages() async => const [];

  @override
  Future<bool> isInstalledAppsPermissionGranted() async => false;
}

void main() {
  setUp(() {
    navigationPort = navigation;
    addTearDown(() => navigationPort = null);
  });

  const goals = [
    'theme',
    'dns',
    'rules',
    'modules',
    'assistant',
    'update',
    'about',
    'outbound',
    'apps',
  ];
  for (final (platform, goal) in [
    for (final goal in goals) (TargetPlatform.android, goal),
    for (final goal in goals)
      if (goal != 'apps') (TargetPlatform.linux, goal),
  ]) {
    testWidgets('${platform.name} overview to $goal in two taps', (tester) async {
      await mockPreferences();
      final android = platform == TargetPlatform.android;
      const size = Size(420, 900);
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final checks = _Checks();
      globalState.packageInfo = PackageInfo(
        appName: 'Test',
        packageName: 'test',
        version: '1.0.0',
        buildNumber: '1',
      );
      final container = ProviderContainer(
        overrides: [
          noMitmCertificate,
          systemActionProvider.overrideWith(_Apps.new),
          profilesProvider.overrideWith(TestProfiles.new),
          scriptsProvider.overrideWith(TestScripts.new),
          globalRulesProvider.overrideWith(TestGlobalRules.new),
          mitmModulesProvider.overrideWith(TestMitmModules.new),
          updateActionProvider.overrideWith(() => checks),
          navigationItemsStateProvider.overrideWithValue(
            NavigationItemsState(
              value: [
                for (final item in navigation.getItems())
                  if (item.label == PageLabel.tools)
                    item.copyWith(
                      builder: (_) => ToolsView(platform: platform),
                    )
                  else if (item.modes.contains(NavigationItemMode.more))
                    item
                  else
                    item.copyWith(builder: (_) => const SizedBox.shrink()),
              ],
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      globalState.container = container;
      container.read(viewSizeProvider.notifier).value = size;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TestApp(includeNavigatorKey: false, child: HomePage()),
        ),
      );
      await tester.pumpAndSettle();
      expect(container.read(currentPageLabelProvider), PageLabel.dashboard);
      await tester.tap(_glyph(AppGlyphs.settings));
      await tester.pumpAndSettle();
      final l = currentAppLocalizations;
      expect(find.text('VPN'), android ? findsOneWidget : findsNothing);
      expect(find.text(l.systemProxy), android ? findsNothing : findsOneWidget);
      expect(find.text(l.tun), android ? findsNothing : findsOneWidget);
      final label = switch (goal) {
        'theme' => l.dark,
        'dns' => l.globalDnsTitle,
        'rules' => l.ruleManagement,
        'modules' => l.captureModules,
        'assistant' => l.aiHelper,
        'update' => l.checkUpdate,
        'about' => l.aboutUpdates,
        'outbound' => l.direct,
        _ => l.accessControl,
      };
      final target = find.text(label);
      final scroll = find
          .descendant(
            of: find.byType(ToolsView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(target, 240, scrollable: scroll);
      await tester.pumpAndSettle();
      expect(target.hitTestable(), findsOneWidget);
      await tester.tap(target.hitTestable());
      await tester.pumpAndSettle();
      switch (goal) {
        case 'theme':
          expect(
            container.read(themeSettingProvider).themeMode,
            ThemeMode.dark,
          );
        case 'dns':
          expect(find.byType(DnsView), findsOneWidget);
          for (final server in [
            'Default Nameserver',
            'Nameserver',
            'Fallback',
            'Proxy Server Nameserver',
            'Direct Nameserver',
          ]) {
            expect(find.text(server), findsOneWidget);
          }
        case 'rules':
          expect(find.byType(RuleManagementView), findsOneWidget);
          expect(find.text(l.globalAddedRules), findsOneWidget);
        case 'modules':
          expect(find.byType(MitmModulesView), findsOneWidget);
          expect(find.text(l.mitmModules), findsOneWidget);
          expect(find.text(l.nullTip(l.mitmModule)), findsOneWidget);
        case 'assistant':
          final assistant = tester.widget<ConnectionAssistant>(
            find.byType(ConnectionAssistant),
          );
          expect(assistant.selected, isNull);
          expect(assistant.visible, isNull);
          expect(find.text(l.aiActivate), findsOneWidget);
          expect(find.text(l.aiList), findsNothing);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.byType(ToolsView), findsOneWidget);
        case 'about':
          expect(find.byType(AboutView), findsOneWidget);
          expect(checks.calls, 0);
        case 'update':
          expect(checks.calls, 1);
          expect(find.byType(AboutView), findsNothing);
        case 'outbound':
          expect(container.read(patchClashConfigProvider).mode, Mode.direct);
        case 'apps':
          expect(find.byType(AccessView), findsOneWidget);
      }
    });
  }
}
