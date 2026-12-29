import 'dart:convert';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/dashboard/globe_calibration.dart';
import 'package:fl_clash/views/dashboard/globe_scene.dart';
import 'package:fl_clash/views/dashboard/globe_texture.dart';
import 'package:fl_clash/views/dashboard/iris_add_tray.dart';
import 'package:fl_clash/views/dashboard/iris_blueprint.dart';
import 'package:fl_clash/views/dashboard/iris_board.dart';
import 'package:fl_clash/views/dashboard/iris_calibration_panel.dart';
import 'package:fl_clash/views/dashboard/iris_modules.dart';
import 'package:fl_clash/views/dashboard/iris_visibility_panel.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';

Future<ProviderContainer> openEditor(
  WidgetTester tester, {
  AppSettingProps settings = const AppSettingProps(),
  Widget hero = const SizedBox.expand(),
  double scale = 1,
  Size size = const Size(390, 844),
  double bottom = 0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final container = ProviderContainer(
    overrides: [
      viewSizeProvider.overrideWithBuild((_, _) => size),
      appSettingProvider.overrideWithBuild((_, _) => settings),
    ],
  );
  addTearDown(container.dispose);
  final controller = ScrollController();
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: TestApp(
        locale: const Locale('zh'),
        child: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              padding: EdgeInsets.only(bottom: bottom),
            ),
            child: IrisBoard(
              controller: controller,
              active: true,
              alert: null,
              hero: hero,
              tile: (slot) => Text('tile-${slot.module.id}'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tap(tester, find.byTooltip(currentAppLocalizations.irisCalibrate));
  return container;
}

Future<void> tap(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void expectCoordinates(String longitude, String latitude) {
  final coordinates = find.descendant(
    of: find.byType(IrisComposition),
    matching: find.byType(Text),
  );
  expect(coordinates.evaluate().map((e) => (e.widget as Text).data).skip(1), [
    longitude,
    '/',
    latitude,
  ]);
}

void main() {
  testWidgets('signed readings keep the divider centered above the safe area', (
    tester,
  ) async {
    await openEditor(tester, size: const Size(360, 600), bottom: 34);
    final composition = find.byType(IrisComposition);
    final reading = tester.widget<IrisComposition>(composition).reading;
    final center = tester.getCenter(composition).dx;
    expect(tester.getCenter(find.text('/')).dx, closeTo(center, .01));
    reading.value = (-179.9, -41.9);
    await tester.pump();
    expectCoordinates('-179.9°', '-41.9°');
    expect(tester.getCenter(find.text('/')).dx, closeTo(center, .01));
    expect(
      tester.getBottomLeft(find.byType(IrisCalibrationPanel)).dy,
      lessThanOrEqualTo(566),
    );
    expect(find.text('7800').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('three readings start in the same column without module codes', (
    tester,
  ) async {
    await openEditor(tester);
    for (final module in [
      IrisModule.speed,
      IrisModule.subscription,
      IrisModule.groups,
    ]) {
      final row = find.byKey(ValueKey(module));
      final value = find.text('tile-${module.id}');
      expect(
        tester.getTopLeft(value).dx - tester.getTopLeft(row).dx,
        closeTo(60, .01),
      );
      expect(find.textContaining('${module.id} ·'), findsNothing);
    }
  });

  testWidgets('rapid density changes settle on one field and selected label', (
    tester,
  ) async {
    await openEditor(
      tester,
      hero: const GlobeScene(
        active: false,
        mode: Mode.rule,
        region: null,
        delay: null,
        ink: Color(0xff142625),
      ),
    );
    await tester.tap(find.text('3200'));
    await tester.pump();
    await tester.tap(find.text('7800'));
    await tester.pumpAndSettle();
    final texture = tester.widget<GlobeTexture>(find.byType(GlobeTexture));
    expect(texture.texture.density.count, 7800);
    expect(texture.view.value, texture.texture);
    expect(
      tester.widget<Text>(find.text('7800')).style!.color,
      const Color(0xff202020),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'reduced motion switches directly and fog reaches both thumb centers',
    (tester) async {
      tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await openEditor(
        tester,
        hero: const GlobeScene(
          active: false,
          mode: Mode.rule,
          region: null,
          delay: null,
          ink: Color(0xff142625),
        ),
      );
      await tester.tap(find.text('3200'));
      await tester.pump();
      final field = tester.widget<GlobeTexture>(find.byType(GlobeTexture));
      expect(field.texture.density.count, 3200);
      final slider = find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.slider == true,
      );
      final track = tester.getRect(slider);
      await tester.tapAt(track.centerLeft + const Offset(9, 0));
      await tester.pump();
      expect(find.text('55%'), findsOneWidget);
      await tester.tapAt(track.centerRight - const Offset(9, 0));
      await tester.pump();
      expect(find.text('135%'), findsOneWidget);
      expect(
        tester.widget<GlobeTexture>(find.byType(GlobeTexture)).texture,
        field.texture,
      );
      expect(tester.takeException(), isNull);
    },
  );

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

  testWidgets(
    'preview changes leave the board intact and cancel keeps saved coordinates',
    (tester) async {
      final container = await openEditor(tester);
      final s = currentAppLocalizations;
      final bar = tester.widget<IrisEditBar>(find.byType(IrisEditBar));
      expectCoordinates('108.0°', '16.0°');
      await tap(tester, find.text(s.irisCentered));
      expect(find.text(s.irisHorizon), findsOneWidget);
      for (final count in ['3200', '7800']) {
        await tap(tester, find.text(count));
        expect(
          tester
              .widget<IrisCalibrationPanel>(find.byType(IrisCalibrationPanel))
              .preview
              .value
              .dotDensity,
          count == '3200' ? 1 : 3,
        );
      }
      final slider = find.byWidgetPredicate(
        (w) =>
            w is Semantics &&
            w.properties.slider == true &&
            w.properties.label == s.irisFog,
      );
      await tester.drag(slider, const Offset(180, 0));
      await tester.pump();
      expect(find.text('135%'), findsOneWidget);
      await tester.drag(slider, const Offset(-180, 0));
      await tester.pump();
      expect(find.text('55%'), findsOneWidget);
      expect(tester.widget(find.byType(IrisEditBar)), same(bar));
      await tap(tester, find.byTooltip(s.reset));
      expectCoordinates('138.0°', '18.0°');
      expect(find.text('95%'), findsOneWidget);
      await tap(tester, find.byTooltip(s.cancel));
      expect(
        container.read(appSettingProvider).irisGlobeLayout,
        const IrisGlobeLayout(),
      );
    },
  );

  testWidgets(
    'globe drag updates coordinates before release and persists on done',
    (tester) async {
      final container = await openEditor(
        tester,
        hero: const GlobeScene(
          active: false,
          mode: Mode.rule,
          region: null,
          delay: null,
          ink: Color(0xff111214),
        ),
      );

      await tap(tester, find.text('7800'));
      final texture = tester.widget<GlobeTexture>(find.byType(GlobeTexture));
      expect(texture.texture.density.count, 7800);
      final s = currentAppLocalizations;
      await tester.tap(find.text(s.irisVisibility));
      await tester.pump();
      await tester.tap(find.byTooltip(s.add));
      await tester.pump();
      await tap(tester, find.text(s.irisGlobe));
      expect(find.byType(IrisAddTray), findsNothing);
      expect(find.byType(IrisVisibilityPanel), findsNothing);
      expect(
        tester.widget<GlobeTexture>(find.byType(GlobeTexture)).texture,
        texture.texture,
      );
      expect(tester.takeException(), isNull);
      final bar = tester.widget<IrisEditBar>(find.byType(IrisEditBar));
      final drag = await tester.startGesture(
        tester.getCenter(find.byType(GlobeScene)),
      );
      for (var i = 0; i < 3; i++) {
        await drag.moveBy(const Offset(20, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.text('108.0°'), findsNothing);
      expect(find.text('16.0°'), findsOneWidget);
      expect(tester.widget(find.byType(IrisEditBar)), same(bar));
      await drag.up();
      await tester.pumpAndSettle();
      await tap(tester, find.text(currentAppLocalizations.done));
      expect(container.read(appSettingProvider).irisGlobeLayout.dotDensity, 3);
      expect(
        container.read(appSettingProvider).irisGlobeLayout.centerLon,
        lessThan(108),
      );
    },
  );

  testWidgets(
    'overlay keeps the globe fixed and all seven visibility levels accessible',
    (tester) async {
      final container = await openEditor(tester);
      final s = currentAppLocalizations;
      final globe = find.byKey(const ValueKey('M01'));
      final before = tester.getRect(globe);
      final panel = find.byType(IrisCalibrationPanel);
      expect(tester.getRect(panel).left, 18);
      await tester.tap(find.text(s.irisVisibility));
      await tester.pump();
      await tester.pumpAndSettle();
      expect(tester.getRect(globe), before);
      final levels = find.descendant(
        of: find.byType(IrisVisibilityPanel),
        matching: find.byType(IrisLevel),
      );
      expect(levels.hitTestable(), findsNWidgets(7));
      expect(tester.widgetList<IrisLevel>(levels).map((e) => e.name), [
        s.outboundExit,
        s.outboundMode,
        s.networkSpeed,
        s.connections,
        s.totalTraffic,
        s.profile,
        s.proxyGroupsShort,
      ]);
      await tap(tester, levels.at(2));
      expect(tester.widget<IrisLevel>(levels.at(2)).level, 'compact');
      await tap(tester, levels.at(2));
      expect(find.text(s.irisHidden), findsNWidgets(2));
      expect(
        tester
            .widget<Opacity>(
              find
                  .descendant(of: levels.at(2), matching: find.byType(Opacity))
                  .last,
            )
            .opacity,
        .65,
      );
      final grip = find.descendant(
        of: find.byType(IrisHandle).first,
        matching: find.byType(IrisLevel),
      );
      await tap(tester, grip);
      expect(tester.widget<IrisLevel>(levels.at(2)).level, 'full');
      await tap(tester, levels.at(2));
      await tap(tester, levels.at(2));
      await tap(tester, find.text(s.done));
      expect(
        container.read(appSettingProvider).irisGlobeLayout.level('speed'),
        'hidden',
      );
      expect(find.text('tile-M02'), findsNothing);
      await tap(tester, find.byTooltip(s.irisCalibrate));
      expect(find.text(s.irisHidden), findsOneWidget);
      await tap(tester, find.byTooltip(s.reset));
      await tap(tester, find.text(s.done));
      expect(
        container.read(appSettingProvider).irisGlobeLayout,
        initialGlobeLayout,
      );
      expect(find.text('tile-M02'), findsOneWidget);
    },
  );

  testWidgets('legacy draft, tray replacement and layout jump round trip', (
    tester,
  ) async {
    final container = await openEditor(tester);
    final s = currentAppLocalizations;
    await tap(tester, find.byTooltip(s.irisImport));
    expect(
      tester
          .widgetList<IrisHandle>(find.byType(IrisHandle))
          .map((h) => h.slot.module.id),
      ['takeover', 'memory', 'lan', 'today', 'services'],
    );
    expect(
      find.textContaining('${s.intranetIP} · ${s.irisOverflow} +'),
      findsOneWidget,
    );
    expect(container.read(appSettingProvider).irisOverviewModules, isNull);
    await tap(tester, find.text(s.networkTakeover));
    expect(find.text('184 dp ✓'), findsOneWidget);
    await tap(tester, find.text('56 dp'));
    await tap(tester, find.byTooltip(s.add));
    expect(find.byType(IrisAddTray), findsOneWidget);
    expect(find.text('5400'), findsNothing);
    expect(
      tester.getSize(find.byType(IrisCalibrationPanel)).height,
      closeTo(844 * .26, .1),
    );
    final controller = tester
        .widget<IrisBoard>(find.byType(IrisBoard))
        .controller;
    await tap(tester, find.text(s.layout));
    expect(controller.offset, greaterThan(0));
    await tap(tester, find.text(s.layout));
    expect(controller.offset, 0);
    await tap(tester, find.text(s.irisGlobe));
    expect(find.byType(IrisAddTray), findsNothing);
    await tap(tester, find.text(s.done));
    final slots = readSlots(
      container.read(appSettingProvider).irisOverviewModules,
    );
    expect(slots.first.tier, IrisTier.small);
    expect(
      slots.skip(1).map((slot) => slot.tier),
      everyElement(IrisTier.large),
    );
  });

  testWidgets('tray drag inserts before a module and removal returns it', (
    tester,
  ) async {
    await openEditor(tester);
    final s = currentAppLocalizations;
    await tap(tester, find.byTooltip(s.add));
    final item = find.text('112 dp\n${s.irisHits}');
    final target = tester.getCenter(find.text(s.networkSpeed));
    final drag = await tester.startGesture(tester.getCenter(item));
    await tester.pump(const Duration(milliseconds: 600));
    await drag.moveTo(target);
    await tester.pump();
    await drag.up();
    await tester.pumpAndSettle();
    expect(
      tester.widget<IrisHandle>(find.byType(IrisHandle).first).slot.module,
      IrisModule.rules,
    );
    expect(item, findsNothing);
    await tap(tester, find.byTooltip(s.remove).first);
    expect(item, findsOneWidget);
    await tap(tester, find.byTooltip(s.add));
    expect(find.text('5400'), findsOneWidget);
  });

  testWidgets(
    'large text expands compact rows and visibility scrolls independently',
    (tester) async {
      final slots = defaultSlots(
        IrisModule.values.where((m) => m != IrisModule.alerts),
      );
      await openEditor(
        tester,
        scale: 1.5,
        settings: AppSettingProps(irisOverviewModules: writeSlots(slots, null)),
      );
      final compact = find.byKey(const ValueKey(IrisModule.connections));
      expect(tester.getSize(compact).height, 84);
      await tap(tester, find.text(currentAppLocalizations.irisVisibility));
      final exit = find.text(currentAppLocalizations.outboundExit);
      final origin = tester.getTopLeft(exit);
      final grid = find.byType(GridView);
      await tester.drag(grid, const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(exit), origin);
      expect(
        find.text(currentAppLocalizations.serviceStatus).hitTestable(),
        findsOneWidget,
      );
      expect(
        tester.widget<IrisBoard>(find.byType(IrisBoard)).controller.offset,
        0,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
