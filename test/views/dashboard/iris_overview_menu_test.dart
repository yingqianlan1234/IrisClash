import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/dashboard/globe_calibration.dart';
import 'package:fl_clash/views/dashboard/iris_modules.dart';
import 'package:fl_clash/views/dashboard/iris_blueprint.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'iris_overview_test.dart';

void main() {
  testWidgets('background motion defaults on and changes only on save', (
    tester,
  ) async {
    final (container, _) = await pumpOverview(
      tester,
      size: const Size(390, 760),
    );
    final s = currentAppLocalizations;
    bool enabled() =>
        container.read(appSettingProvider).irisGlobeLayout.backgroundMotion;
    Future<void> tap(Finder target) async {
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    expect(enabled(), isTrue);
    for (final value in [false, true]) {
      await tap(find.byTooltip(s.irisEditLayout));
      await tap(find.text(s.irisEditLayout));
      await tap(find.text(s.irisBackgroundMotion));
      expect(enabled(), !value);
      await tap(find.byTooltip(s.save));
      expect(enabled(), value);
    }
  });

  testWidgets('keyboard order and size stay in draft until save', (
    tester,
  ) async {
    final (container, _) = await pumpOverview(
      tester,
      size: const Size(390, 760),
    );
    final s = currentAppLocalizations;
    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tap(find.byTooltip(s.irisEditLayout));
    final grip = find
        .descendant(
          of: find.byType(IrisHandle).last,
          matching: find.byType(CustomPaint),
        )
        .last;
    Focus.of(tester.element(grip)).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    await tap(
      find.descendant(
        of: find.byKey(const ValueKey(IrisModule.speed)),
        matching: find.byTooltip(s.irisMedium),
      ),
    );
    await tap(find.text(s.large).last);
    expect(container.read(appSettingProvider).irisOverviewModules, isNull);
    await tap(find.byTooltip(s.save));
    final saved = readSlots(
      container.read(appSettingProvider).irisOverviewModules,
    );
    expect(saved[3], (module: IrisModule.speed, tier: IrisTier.large));
    await tap(find.byTooltip(s.irisEditLayout));
    await tap(find.text(s.irisEditLayout));
    expect(find.text(s.irisImport), findsNothing);
    await tap(find.text(s.reset));
    await tap(find.byTooltip(s.save));
    expect(
      readSlots(container.read(appSettingProvider).irisOverviewModules),
      readSlots(null),
    );
  });
}
