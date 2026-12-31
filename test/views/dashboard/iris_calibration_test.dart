import 'dart:convert';
import 'package:fl_clash/views/dashboard/widgets/current_outbound_toggle.dart';
import 'package:fl_clash/views/dashboard/iris_telemetry.dart';
import 'package:fl_clash/views/dashboard/iris_blueprint.dart';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/dashboard/iris_calibration_panel.dart';
import 'package:fl_clash/views/dashboard/iris_modules.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'iris_overview_test.dart';

void main() {
  test('only absent configuration uses the installation camera', () {
    final fresh = Config.realFromJson(null);
    final globe = fresh.appSettingProps.irisGlobeLayout;
    expect(
      (globe.centerLon, globe.centerLat, globe.preset, globe.fogIntensity),
      (138, 18, 'limb', .95),
    );
    for (final point in [(108.0, 16.0), (-73.8, 41.1), (138.0, 18.0)]) {
      final saved = IrisGlobeLayout(
        centerLon: point.$1,
        centerLat: point.$2,
        dotDensity: 3,
        fogIntensity: .81,
        anchors: const {'exit': 'hidden'},
      );
      final config = fresh.copyWith(
        appSettingProps: AppSettingProps(irisGlobeLayout: saved),
      );
      final json = jsonDecode(jsonEncode(config)) as Map<String, dynamic>;
      expect(Config.realFromJson(json).appSettingProps.irisGlobeLayout, saved);
      (json['appSettingProps'] as Map<String, dynamic>).remove(
        'irisGlobeLayout',
      );
      expect(
        Config.realFromJson(json).appSettingProps.irisGlobeLayout,
        const IrisGlobeLayout(),
      );
    }
  });
  testWidgets('filter actions and change refresh without touching live state', (
    tester,
  ) async {
    final (container, action) = await pumpOverview(
      tester,
      size: const Size(390, 844),
    );
    final s = currentAppLocalizations;
    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tap(find.byTooltip(s.irisEditLayout));
    await tester.enterText(find.byType(EditableText), s.irisInterval);
    await tester.pumpAndSettle();
    expect(find.byTooltip(s.remove), findsOneWidget);
    await tap(find.text(s.irisRate));
    await tap(find.byTooltip(s.irisSecond));
    await tap(find.text(s.secondsCount(5)).last);
    expect(container.read(appSettingProvider).irisGlobeLayout.anchors, isEmpty);
    expect(action.changedModes, isEmpty);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tap(find.text(s.cancel).last);
    expect(find.byType(IrisCalibrationPanel), findsOneWidget);
    await tap(find.byTooltip(s.save));
    expect(
      container.read(appSettingProvider).irisGlobeLayout.anchors['interval'],
      '5',
    );
  });
  testWidgets('hide keeps the slot and the camera after saving', (
    tester,
  ) async {
    final (container, _) = await pumpOverview(tester);
    final s = currentAppLocalizations;
    final old = container.read(appSettingProvider).irisGlobeLayout;
    await tester.tap(find.byTooltip(s.irisEditLayout));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(s.irisHide).last);
    await tester.pump();
    await tester.tap(find.byTooltip(s.save));
    await tester.pumpAndSettle();
    final settings = container.read(appSettingProvider);
    expect(
      settings.irisGlobeLayout,
      old.copyWith(anchors: const {'speed': 'hidden'}),
    );
    expect(readSlots(settings.irisOverviewModules), readSlots(null));
    expect(find.byKey(const ValueKey('M02')), findsNothing);
  });
  testWidgets('keyboard leaves the footer accessible and the list scrollable', (
    tester,
  ) async {
    await pumpOverview(tester, size: const Size(360, 640));
    final s = currentAppLocalizations;
    await tester.tap(find.byTooltip(s.irisEditLayout));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 290);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    final footer = tester.getRect(find.byTooltip(s.save));
    expect(footer.bottom, lessThanOrEqualTo(350));
    await tester.drag(
      find.byType(CustomScrollView).last,
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byTooltip(s.save)), footer);
    expect(tester.takeException(), isNull);
  });
  testWidgets('cancel after removal discards the draft', (tester) async {
    final (container, _) = await pumpOverview(tester, running: false);
    final s = currentAppLocalizations;
    expect(find.text(s.irisOffline), findsOneWidget);
    await tester.tap(find.byTooltip(s.irisEditLayout));
    await tester.pumpAndSettle();
    expect(find.byType(IrisHandle), findsNWidgets(5));
    await tester.tap(find.byTooltip(s.remove).last);
    await tester.pumpAndSettle();
    expect(find.byType(IrisHandle), findsNWidgets(4));
    await tester.tap(find.byTooltip(s.cancel));
    await tester.pumpAndSettle();
    expect(container.read(appSettingProvider).irisOverviewModules, isNull);
    expect(find.byType(IrisSpeed), findsOneWidget);
  });
  testWidgets('restore switch before saving and add a candidate', (
    tester,
  ) async {
    final (container, _) = await pumpOverview(tester);
    final s = currentAppLocalizations;
    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tap(find.byTooltip(s.irisEditLayout));
    await tap(find.byTooltip(s.remove).first);
    await tap(find.byTooltip(s.save));
    expect(container.read(appSettingProvider).irisOverviewModules, isNull);
    await tap(find.text(s.restore));
    expect(find.byType(IrisPowerSwitch), findsOneWidget);
    await tap(find.byTooltip(s.irisEditLayout));
    await tap(find.byTooltip(s.add).first);
    await tap(find.byTooltip(s.save));
    expect(
      readSlots(container.read(appSettingProvider).irisOverviewModules).length,
      6,
    );
  });
  testWidgets('long press and drag a six dot grip', (tester) async {
    final (container, _) = await pumpOverview(tester);
    final s = currentAppLocalizations;
    await tester.longPressAt(const Offset(20, 300));
    await tester.pumpAndSettle();
    final grip = find.byType(IrisHandle).last;
    await tester.timedDrag(
      grip,
      const Offset(0, -67),
      const Duration(milliseconds: 500),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(s.save));
    await tester.pumpAndSettle();
    expect(
      readSlots(
        container.read(appSettingProvider).irisOverviewModules,
      ).last.module,
      IrisModule.quota,
    );
  });
}
