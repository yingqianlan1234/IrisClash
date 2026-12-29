import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/config/dns.dart';
import 'package:fl_clash/views/config/general.dart';
import 'package:fl_clash/views/config/iris_config_canvas.dart';
import 'package:fl_clash/views/config/mitm.dart';
import 'package:fl_clash/views/config/mitm_modules.dart';
import 'package:fl_clash/views/config/network.dart';
import 'package:fl_clash/views/config/tailscale.dart';
import 'package:fl_clash/views/connection/diagnostic_dns.dart';
import 'package:fl_clash/views/dashboard/widgets/memory_info.dart';
import 'package:fl_clash/views/dashboard/widgets/service_status_sheet.dart';
import 'package:fl_clash/views/diagnostics.dart';
import 'package:fl_clash/views/navigation.dart';
import 'package:fl_clash/views/theme.dart';
import 'package:fl_clash/views/views.dart';
import 'package:fl_clash/widgets/widgets.dart' show IrisDetentSwitch;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/glyph_finders.dart';
import '../helpers/mitm_fakes.dart';
import '../helpers/test_app.dart';
import '../helpers/test_database_providers.dart';
import '../helpers/test_profiles.dart';

Future<void> _openTask(WidgetTester tester, String name) async {
  final row = find.text(name);
  if (row.evaluate().isEmpty)
    await tester.scrollUntilVisible(
      row,
      280,
      scrollable: find.byType(Scrollable).first,
    );
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'ToolsView does not invoke navigation item builders until an item is opened',
    (tester) async {
      var builds = 0;
      final item = NavigationItem(
        glyph: AppGlyphs.logs,
        label: PageLabel.logs,
        modes: const [NavigationItemMode.more],
        builder: (_) {
          builds++;
          return const Text('lazy-tool-target');
        },
      );
      final container = ProviderContainer(
        overrides: [
          noMitmCertificate,
          moreToolsSelectorStateProvider.overrideWithValue(
            MoreToolsSelectorState(navigationItems: [item]),
          ),
        ],
      );
      addTearDown(container.dispose);
      globalState.container = container;
      tester.view.physicalSize = const Size(420, 840);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      container.read(viewSizeProvider.notifier).value = const Size(420, 840);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TestApp(child: ToolsView()),
        ),
      );
      await tester.pump();

      expect(builds, 0);

      await _openTask(tester, currentAppLocalizations.diagnosticsTitle);

      expect(builds, 1);
      expect(find.text('lazy-tool-target'), findsOneWidget);
    },
  );

  testWidgets(
    'direct settings retain the legacy entries and isolate startup preferences',
    (tester) async {
      const size = Size(420, 2400);
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final container = ProviderContainer(
        overrides: [
          noMitmCertificate,
          scriptsProvider.overrideWith(TestScripts.new),
          globalRulesProvider.overrideWith(
            () => TestGlobalRules(const [
              Rule(
                id: 1,
                content: 'home.example',
                ruleTarget: 'DIRECT',
                order: '1',
              ),
            ]),
          ),
          profilesProvider.overrideWith(TestProfiles.new),
          navigationItemsStateProvider.overrideWithValue(
            NavigationItemsState(value: navigation.getItems()),
          ),
        ],
      );
      addTearDown(container.dispose);
      globalState.container = container;
      container.read(viewSizeProvider.notifier).value = size;
      globalState.appEnv = 'dev';
      container
          .read(appSettingProvider.notifier)
          .update((s) => s.copyWith(developerMode: true));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TestApp(child: ToolsView()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(IrisConfigCanvas), findsOneWidget);
      expect(find.textContaining('Security boundary'), findsOneWidget);
      final l = currentAppLocalizations;
      for (final name in [
        l.networkRouting,
        l.globalDnsTitle,
        l.networkAndCore,
        l.profileManagement,
        l.ruleManagement,
        l.backupAndRestore,
        l.captureModules,
        l.diagnosticsTitle,
        l.appearanceLanguage,
      ]) {
        expect(find.text(name).hitTestable(), findsOneWidget);
      }
      expect(find.text(l.dnsQueries), findsNothing);
      await tester.tap(find.byGlyph(AppGlyphs.search).first);
      await tester.pumpAndSettle();
      for (final (alias, destination) in [
        (l.formerTaskProfiles, l.profileManagement),
        (l.taskLogs, l.diagnosticsTitle),
        (l.taskPrivacy, l.captureModules),
        (l.taskPrivacy, l.backupAndRestore),
        (l.taskAppearance, l.appearanceLanguage),
        (l.taskNetwork, l.networkAndCore),
        (l.taskCore, l.globalDnsTitle),
        (l.profiles, l.profileManagement),
        (l.resources, l.ruleManagement),
        (l.profileResources, l.ruleManagement),
        (l.addedRules, l.ruleManagement),
      ]) {
        await tester.enterText(find.byType(EditableText), alias);
        await tester.pumpAndSettle();
        final title = destination == l.globalDnsTitle
            ? destination
            : '$destination · ${l.searchGlobal}';
        expect(find.text(title).hitTestable(), findsOneWidget);
      }
      await tester.enterText(find.byType(EditableText), l.httpCapture);
      await tester.pumpAndSettle();
      expect(
        find
            .descendant(
              of: find.byType(IrisConfigCanvas),
              matching: find.text('${l.httpCapture} · ${l.searchGlobal}'),
            )
            .hitTestable(),
        findsOneWidget,
      );
      await tester.enterText(find.byType(EditableText), 'DNS queries');
      await tester.pumpAndSettle();
      final result = find.descendant(
        of: find.byType(IrisConfigCanvas),
        matching: find.text('${l.dnsQueries} · ${l.searchGlobal}'),
      );
      expect(result.hitTestable(), findsOneWidget);
      expect(find.text(l.taskNetwork), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(l.taskProfiles), findsOneWidget);
      expect(find.text(l.formerResources), findsOneWidget);
      await _openTask(tester, l.ruleManagement);
      expect(find.text(l.globalAddedRules), findsOneWidget);
      expect(find.text(l.advancedResources), findsOneWidget);
      expect(find.text(l.autoUpdate), findsNothing);
      expect(find.text('home.example'), findsOneWidget);
      await tester.tap(find.text(l.script));
      await tester.pumpAndSettle();
      expect(find.text('home.example'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _openTask(tester, l.ruleManagement);
      expect(find.text('home.example'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _openTask(tester, l.diagnosticsTitle);
      expect(find.byType(DiagnosticsView), findsOneWidget);
      expect(find.byType(LogsView), findsOneWidget);
      await _openTask(tester, l.statusMemory);
      for (final name in [
        l.logcat,
        l.serviceStatus,
        l.memoryInfo,
        l.dnsQueries,
      ]) {
        expect(find.text(name).hitTestable(), findsOneWidget);
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _openTask(tester, l.morePreferences);
      await tester.ensureVisible(find.text(l.developerOptions));
      await tester.pumpAndSettle();
      expect(find.text(l.developerOptions).hitTestable(), findsOneWidget);
      await tester.tap(find.text('Startup and background'));
      await tester.pumpAndSettle();
      expect(find.text('Auto run'), findsNothing);
      expect(find.text('On demand'), findsNothing);
      final before = container.read(appSettingProvider);
      await tester.tap(find.text('Minimize on exit'));
      await tester.pumpAndSettle();
      expect(
        container.read(appSettingProvider),
        before.copyWith(minimizeOnExit: !before.minimizeOnExit),
      );
    },
  );

  testWidgets(
    'security summary follows active switches and returns after last close',
    (tester) async {
      final container = ProviderContainer(
        overrides: [
          noMitmCertificate,
          profilesProvider.overrideWith(TestProfiles.new),
        ],
      );
      addTearDown(container.dispose);
      globalState.container = container;
      final config = container.read(patchClashConfigProvider.notifier);
      config.update(
        (v) => v.copyWith(
          allowLan: false,
          externalController: ExternalControllerStatus.close,
        ),
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TestApp(child: ToolsView()),
        ),
      );
      await tester.pumpAndSettle();
      final l = currentAppLocalizations;
      expect(find.textContaining(l.securityOff), findsNothing);
      final loading = container.read(loadingProvider(LoadingTag.mitm).notifier);
      loading.start();
      container.read(initProvider.notifier).value = true;
      await tester.pump();
      expect(find.textContaining(l.securityOff), findsNothing);
      await loading.stop();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining(l.securityOff));
      await tester.pumpAndSettle();
      for (final name in [
        l.allowLan,
        l.externalController,
        l.httpsDecryption,
      ]) {
        expect(find.text(name).hitTestable(), findsOneWidget);
      }
      await tester.tap(find.textContaining(l.securityOff));
      await tester.pumpAndSettle();
      expect(find.text(l.allowLan), findsNothing);
      expect(find.textContaining(l.securityOff), findsOneWidget);
      config.update(
        (v) => v.copyWith(
          allowLan: true,
          externalController: ExternalControllerStatus.open,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(l.allowLan), findsOneWidget);
      expect(find.text(l.externalController), findsOneWidget);
      await tester.tap(find.text(l.allowLan));
      await tester.pumpAndSettle();
      expect(find.text(l.allowLan), findsOneWidget);
      expect(container.read(patchClashConfigProvider).allowLan, isFalse);
      expect(find.text(l.httpsDecryption), findsOneWidget);
      await tester.tap(find.byGlyph(AppGlyphs.search).first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), l.themeMode);
      await tester.pumpAndSettle();
      expect(
        find.text('${l.themeMode} · ${l.searchGlobal}').hitTestable(),
        findsNWidgets(2),
      );
      expect(find.text(l.externalController).hitTestable(), findsOneWidget);
      await tester.enterText(find.byType(EditableText), 'no-match');
      await tester.pumpAndSettle();
      expect(find.text(l.allowLan).hitTestable(), findsOneWidget);
      expect(find.text(l.httpsDecryption).hitTestable(), findsOneWidget);
      expect(find.text(l.externalController), findsOneWidget);
      await tester.tap(find.text(l.externalController));
      await tester.pumpAndSettle();
      expect(find.textContaining(l.securityOff), findsOneWidget);
    },
  );

  testWidgets(
    'capture switch changes only capture and keeps the module route closed',
    (tester) async {
      const size = Size(390, 2400);
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final container = ProviderContainer(
        overrides: [
          noMitmCertificate,
          profilesProvider.overrideWith(TestProfiles.new),
        ],
      );
      addTearDown(container.dispose);
      globalState.container = container;
      container.read(viewSizeProvider.notifier).value = size;
      container.read(initProvider.notifier).value = true;
      final patch = container.read(patchClashConfigProvider.notifier);
      patch.update(
        (s) => s.copyWith(
          allowLan: false,
          externalController: ExternalControllerStatus.close,
          mitm: s.mitm.copyWith(enable: false, capture: true),
        ),
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TestApp(child: ToolsView()),
        ),
      );
      await tester.pumpAndSettle();
      final l = currentAppLocalizations;
      final control = find.descendant(
        of: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == l.httpCapture,
        ),
        matching: find.byType(IrisDetentSwitch),
      );
      expect(tester.widget<IrisDetentSwitch>(control).value, isFalse);
      expect(find.text(l.captureNeedsDecryption), findsOneWidget);
      patch.update((s) => s.copyWith(mitm: s.mitm.copyWith(enable: true)));
      await tester.pumpAndSettle();
      expect(tester.widget<IrisDetentSwitch>(control).value, isTrue);
      for (final label in [
        l.allowLan,
        l.externalController,
        l.httpsDecryption,
      ]) {
        expect(find.text(label).hitTestable(), findsOneWidget);
      }
      final before = container.read(patchClashConfigProvider);
      await tester.tap(control);
      await tester.pumpAndSettle();
      expect(
        container.read(patchClashConfigProvider),
        before.copyWith(mitm: before.mitm.copyWith(capture: false)),
      );
      expect(find.byType(MitmModulesView), findsNothing);
      expect(find.text(l.httpsDecryption), findsOneWidget);
      await tester.tap(control);
      await tester.pumpAndSettle();
      expect(container.read(patchClashConfigProvider), before);
    },
  );

  final toolDestinations = <String, Type>{
    'Network': NetworkListView,
    'Tailscale': TailscaleView,
    'Theme': ThemeView,
    'Backup and restore': BackupAndRestore,
    'General': GeneralView,
    'DNS': DnsView,
    'Options': MitmOptionsView,
  };

  for (final entry in toolDestinations.entries) {
    testWidgets('tools opens ${entry.key}', (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = ProviderContainer(
        overrides: [
          noMitmCertificate,
          mitmModulesProvider.overrideWith(TestMitmModules.new),
          profilesProvider.overrideWith(TestProfiles.new),
        ],
      );
      addTearDown(container.dispose);
      globalState.container = container;
      container
          .read(viewSizeProvider.notifier)
          .update((_) => const Size(1400, 1000));

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TestApp(child: ToolsView()),
        ),
      );
      await tester.pump();

      final l = currentAppLocalizations;
      if (entry.key == 'Options') await _openTask(tester, l.captureModules);
      if (entry.key == 'Tailscale') await _openTask(tester, l.networkAndCore);
      if (entry.key == 'General') {
        await tester.tap(find.byGlyph(AppGlyphs.search).first);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(EditableText), l.general);
        await tester.pumpAndSettle();
      }
      if (entry.value == MitmOptionsView) {
        expect(
          find.descendant(
            of: find.byType(MitmModulesView),
            matching: find.text(l.captureModules),
          ),
          findsOneWidget,
        );
        expect(find.text(l.mitmModules), findsOneWidget);
        expect(find.byType(MitmSection), findsOneWidget);
      }
      final target = entry.key == 'Options'
          ? find.text(l.options)
          : find.descendant(
              of: find.byType(IrisConfigCanvas),
              matching: find.text(switch (entry.key) {
                'General' => '${l.coreAndGeneral} · ${l.searchGlobal}',
                'DNS' => l.globalDnsTitle,
                'Network' => l.networkAndCore,
                'Theme' => l.appearanceLanguage,
                _ => entry.key,
              }),
            );
      for (var i = 0; i < 10 && target.evaluate().isEmpty; i++) {
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
        await tester.pump();
      }
      expect(target, findsOneWidget);
      await tester.ensureVisible(target);
      await tester.pump();
      await tester.tap(target);
      await tester.pumpAndSettle();

      expect(find.byType(entry.value), findsOneWidget);
      if (entry.value == GeneralView || entry.value == NetworkListView) {
        expect(find.byType(NetworkListView), findsOneWidget);
        expect(find.text(l.networkAndCore), findsOneWidget);
        expect(
          tester.widget<GeneralView>(find.byType(GeneralView)).expandCore,
          entry.value == GeneralView,
        );
      }
      expect(tester.takeException(), null);
    });
  }

  for (final (label, tab, panel) in [
    ('DNS queries', DiagnosticTab.dns, null),
    ('Service status', DiagnosticTab.status, DiagnosticPanel.service),
    ('Memory info', DiagnosticTab.status, DiagnosticPanel.memory),
  ]) {
    testWidgets('legacy search opens $label in diagnostics', (tester) async {
      final container = ProviderContainer(
        overrides: [
          noMitmCertificate,
          profilesProvider.overrideWith(TestProfiles.new),
        ],
      );
      addTearDown(container.dispose);
      globalState.container = container;
      const size = Size(1200, 1000);
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      container.read(viewSizeProvider.notifier).value = size;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TestApp(child: ToolsView()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byGlyph(AppGlyphs.search).first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), label);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(IrisConfigCanvas),
          matching: find.text(
            '$label · ${currentAppLocalizations.searchGlobal}',
          ),
        ),
      );
      await tester.pumpAndSettle();
      final destination = tester.widget<DiagnosticsView>(
        find.byType(DiagnosticsView, skipOffstage: false),
      );
      expect(destination.initialTab, tab);
      expect(destination.panel, panel);
      switch (panel) {
        case null:
          expect(find.byType(DiagnosticDnsView), findsOneWidget);
        case DiagnosticPanel.service:
          expect(find.byType(ServiceStatusSheet), findsOneWidget);
        case DiagnosticPanel.memory:
          final sheet = tester.widget<MemoryDetailSheet>(
            find.byType(MemoryDetailSheet),
          );
          expect(sheet.coreInProcess, system.isAndroid);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('tools opens the logs without rebuilding for each log', (
    tester,
  ) async {
    const window = Size(390, 844);
    tester.view.physicalSize = window;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer(
      overrides: [
        noMitmCertificate,
        profilesProvider.overrideWith(TestProfiles.new),
      ],
    );
    addTearDown(container.dispose);
    globalState.container = container;
    navigationPort = navigation;
    addTearDown(() => navigationPort = null);
    container.read(viewSizeProvider.notifier).update((_) => window);
    container
        .read(appSettingProvider.notifier)
        .update((state) => state.copyWith(openLogs: true));
    final logs = container.read(logsProvider.notifier);
    for (var i = 0; i < 3; i++) {
      logs.add(Log(payload: 'log $i', dateTime: '2024-01-01 12:00:0$i'));
    }

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TestApp(child: ToolsView()),
      ),
    );
    await tester.pump();

    var rebuilt = 0;
    debugOnRebuildDirtyWidget = (element, _) {
      if (element.findAncestorWidgetOfExactType<ToolsView>() != null) {
        rebuilt++;
      }
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    logs.add(const Log(payload: 'log 3', dateTime: '2024-01-01 12:00:03'));
    await tester.pump();
    debugOnRebuildDirtyWidget = null;
    expect(rebuilt, 0);

    await _openTask(tester, currentAppLocalizations.diagnosticsTitle);

    expect(find.byType(LogsView), findsOneWidget);
    expect(tester.takeException(), null);
  });
}
