import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/dashboard/iris_modules.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'iris_overview_test.dart';

void main() {
  testWidgets('handle menu reorders, resizes and saves a draft once', (
    tester,
  ) async {
    final (container, _) = await pumpOverview(
      tester,
      size: const Size(390, 670),
    );
    final s = currentAppLocalizations;
    Future<void> tap(Finder target) async {
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap(find.byTooltip(s.irisCalibrate));
    await tap(find.textContaining('M02 ·'));
    await tap(find.text(s.irisDown));
    final reveal = Scrollable.ensureVisible(
      tester.element(find.textContaining('M02 ·')),
      alignment: 0.0,
      duration: const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();
    await reveal;
    await tap(find.textContaining('M02 ·'));
    await tap(find.text('184 dp'));
    expect(find.textContaining(s.irisOverflow), findsOneWidget);
    expect(container.read(appSettingProvider).irisOverviewModules, isNull);
    await tap(find.text(s.done));
    final saved = readSlots(
      container.read(appSettingProvider).irisOverviewModules,
    );
    expect(saved.first.module, IrisModule.connections);
    expect(saved[1], (module: IrisModule.speed, tier: IrisTier.large));
    await tester.ensureVisible(find.byTooltip(s.irisCalibrate));
    await tester.pumpAndSettle();
    await tap(find.byTooltip(s.irisCalibrate));
    expect(find.byTooltip(s.irisImport), findsNothing);
    await tap(find.byTooltip(s.reset));
    await tap(find.text(s.done));
    expect(
      readSlots(container.read(appSettingProvider).irisOverviewModules),
      readSlots(null),
    );
  });
}
