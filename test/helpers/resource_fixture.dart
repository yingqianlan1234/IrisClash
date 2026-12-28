import 'dart:async';

import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/action.dart';
import 'package:fl_clash/providers/database.dart';
import 'package:fl_clash/providers/mitm.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/rule_management.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_app.dart';
import 'test_database_providers.dart';
import 'test_profiles.dart';

class UpdatingModule extends MitmModulesAction {
  UpdatingModule({this.gate});

  final Completer<void>? gate;
  final updated = <int>[];

  @override
  Future<MitmModule> updateModule(MitmModule module) async {
    if (gate != null) {
      await gate!.future;
    }
    updated.add(module.id);
    return module.copyWith(enabled: false, accepted: null, scripts: 1);
  }
}

// `getFileInfo` stats the file on the real event loop, outside fake-async.
Future<void> settleResources(WidgetTester tester, {int rounds = 1}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

ProviderContainer resourceContainer({
  List<IconSet> iconSets = const [],
  List<ClashProvider> ruleProviders = const [],
  List<Script> scripts = const [],
  List<MitmModule> modules = const [],
  MitmModulesAction Function()? mitmModulesAction,
  MitmModuleDetails? moduleContent,
}) {
  final container = ProviderContainer(
    overrides: [
      profilesProvider.overrideWith(TestProfiles.new),
      mitmModuleStatusProvider.overrideWith((_) async => const {}),
      iconSetsProvider.overrideWith(() => TestIconSets(iconSets)),
      clashProvidersProvider.overrideWith(
        () => TestClashProviders(ruleProviders),
      ),
      scriptsProvider.overrideWith(() => TestScripts(scripts)),
      mitmModulesProvider.overrideWith(() => TestMitmModules(modules)),
      if (mitmModulesAction != null)
        mitmModulesActionProvider.overrideWith(mitmModulesAction),
      if (moduleContent != null)
        for (final module in modules)
          mitmModuleContentProvider(
            module.id,
          ).overrideWithBuild((_, _) async => moduleContent),
    ],
  );
  addTearDown(container.dispose);
  globalState.container = container;
  return container;
}

Future<void> pumpUntilResource(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100; i++) {
    await settleResources(tester);
    if (finder.evaluate().isNotEmpty) {
      return;
    }
  }
  fail('timed out waiting for $finder');
}

Future<void> pumpResources(
  WidgetTester tester,
  ProviderContainer container,
) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const TestApp(child: RuleManagementView(showResources: true)),
    ),
  );
}
