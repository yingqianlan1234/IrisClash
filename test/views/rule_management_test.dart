import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/config/filters.dart';
import 'package:fl_clash/views/config/mitm_module_detail.dart';
import 'package:fl_clash/views/config/scripts.dart';
import 'package:fl_clash/views/rule_management.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_paths.dart';
import '../helpers/module_reads.dart';
import '../helpers/resource_fixture.dart';
import '../helpers/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory home;
  setUpAll(() async {
    home = Directory.systemTemp.createTempSync('rule-management-');
    await useAppPaths(home);
  });
  tearDownAll(() => home.deleteSync(recursive: true));

  testWidgets('advanced resources return to the script tab after a detail', (
    tester,
  ) async {
    const size = Size(1000, 1600);
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final date = DateTime(2026);
    final container = resourceContainer(
      scripts: [Script(id: 1, label: 'Local script', lastUpdateTime: date)],
      modules: [
        MitmModule(
          id: 7,
          name: 'Remote module',
          url: 'https://example.com/module.sgmodule',
          lastUpdateTime: date,
        ),
      ],
      moduleContent: moduleDetails('', moduleRead()),
    );
    container.read(viewSizeProvider.notifier).value = size;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TestApp(
          child: RuleManagementView(initialTab: RuleTab.scripts),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final l = currentAppLocalizations;
    expect(find.byType(ScriptsView), findsOneWidget);
    expect(find.text('Local script'), findsOneWidget);
    expect(find.text(l.filters), findsNothing);
    await tester.tap(find.text(l.advancedResources));
    await pumpUntilResource(tester, find.text('Remote module'));
    await tester.pumpAndSettle();
    expect(find.byType(Scaffold), findsOneWidget);
    expect(find.text('Local script'), findsNothing);
    for (final name in [
      l.localProxies,
      l.ruleProviders,
      l.filters,
      l.iconSets,
    ]) {
      expect(find.text(name).hitTestable(), findsOneWidget);
    }
    await tester.tap(find.text(l.filters));
    await tester.pumpAndSettle();
    expect(find.byType(FiltersView), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remote module'));
    await tester.pumpAndSettle();
    expect(tester.widget<MitmModuleView>(find.byType(MitmModuleView)).id, 7);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(l.autoUpdate), findsOneWidget);
    await tester.tap(find.text(l.advancedResources));
    await tester.pumpAndSettle();
    expect(find.byType(ScriptsView), findsOneWidget);
    expect(find.text('Local script'), findsOneWidget);
    expect(find.byTooltip(l.add), findsOneWidget);
    expect(find.text(l.autoUpdate), findsNothing);
  });
}
