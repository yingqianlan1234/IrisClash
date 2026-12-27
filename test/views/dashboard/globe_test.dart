import 'dart:convert';

import 'package:fl_clash/models/config.dart';
import 'package:fl_clash/views/dashboard/globe_calibration.dart';
import 'package:fl_clash/views/dashboard/globe_geometry.dart';
import 'package:fl_clash/views/dashboard/globe_texture.dart';
import 'package:fl_clash/views/dashboard/globe_frames.dart';
import 'package:fl_clash/views/dashboard/iris_modules.dart';
import 'package:fl_clash/views/dashboard/globe_scene.dart';
import 'package:fl_clash/views/dashboard/particle_core.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('flow keeps the baked camera and stops offstage', (tester) async {
    Widget scene(bool visible) => Directionality(
      textDirection: TextDirection.ltr,
      child: TickerMode(
        enabled: visible,
        child: const MediaQuery(
          data: MediaQueryData(),
          child: Center(
            child: SizedBox.square(
              dimension: 240,
              child: GlobeScene(
                active: true,
                mode: Mode.rule,
                region: 'SG',
                delay: 40,
                surface: Color(0xff08121a),
                ink: Color(0xffeef5f8),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(scene(true));
    await tester.pump(const Duration(seconds: 1));
    final globe = tester.widget<GlobeTexture>(find.byType(GlobeTexture));
    final key = globe.texture;
    var signals = 0;
    final orbit = tester
        .widget<CustomPaint>(find.byKey(const ValueKey(GlobeLink.normal)))
        .painter!;
    void count() => signals++;
    orbit.addListener(count);
    await tester.pump(const Duration(seconds: 5));
    expect(globe.view.value, key);
    expect(signals, greaterThan(0));
    await tester.pumpWidget(scene(false));
    signals = 0;
    await tester.pump(const Duration(seconds: 1));
    expect(signals, 0);
    await tester.pumpWidget(scene(true));
    await tester.pump();
    signals = 0;
    await tester.pump(const Duration(seconds: 1));
    expect(signals, greaterThan(0));
    orbit.removeListener(count);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('a vertical drag carries both layers and suspends orbit paints', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: MediaQueryData(),
          child: SingleChildScrollView(
            child: Column(
              children: [
                SizedBox.square(
                  dimension: 320,
                  child: GlobeScene(
                    active: true,
                    mode: Mode.rule,
                    region: 'SG',
                    delay: 40,
                    ink: Color(0xffffffff),
                  ),
                ),
                SizedBox(height: 900),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    final dots = find.byType(GlobeTexture);
    final layer = find.byKey(const ValueKey(GlobeLink.normal));
    final before = tester.getTopLeft(dots);
    final camera = tester.widget<GlobeTexture>(dots).view;
    final key = camera.value;
    final drag = await tester.startGesture(tester.getCenter(dots));
    await drag.moveBy(const Offset(0, -50));
    await tester.pump();
    await drag.moveBy(const Offset(0, -60));
    await tester.pump();
    expect(tester.getTopLeft(dots).dy, lessThan(before.dy));
    expect(tester.getRect(layer), tester.getRect(dots));
    expect(camera.value, key);
    var signals = 0;
    final orbit = tester
        .widget<CustomPaint>(find.byKey(const ValueKey(GlobeLink.normal)))
        .painter!;
    void count() => signals++;
    orbit.addListener(count);
    await tester.pump(const Duration(milliseconds: 200));
    expect(signals, 0);
    orbit.removeListener(count);
    await drag.up();
    await tester.pump();
    expect(TickerMode.valuesOf(tester.element(dots)).enabled, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('no idle orbit repaint without a destination', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: MediaQueryData(),
          child: Center(
            child: SizedBox.square(
              dimension: 240,
              child: GlobeScene(
                active: true,
                mode: Mode.rule,
                region: null,
                delay: null,
                ink: Color(0xffffffff),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final globe = tester.widget<GlobeTexture>(find.byType(GlobeTexture));
    final orbit = tester
        .widget<CustomPaint>(find.byKey(const ValueKey(GlobeLink.normal)))
        .painter!;
    var signals = 0;
    void count() => signals++;
    orbit.addListener(count);
    await tester.pump(const Duration(seconds: 4));
    expect(signals, 0);
    expect(globe.view.value, globe.texture);
    orbit.removeListener(count);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('several high refresh ticks share one repaint signal', (
    tester,
  ) async {
    final animation = AnimationController(
      vsync: tester,
      duration: const Duration(seconds: 1),
    );
    var count = 0;
    final frames = GlobeFrames([animation])..addListener(() => count++);
    animation.forward();
    await tester.pump();
    final first = count;
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 8));
    }
    expect(count - first, 1);
    frames.dispose();
    animation.dispose();
  });

  testWidgets('calibration clamps latitude and releases textures on exit', (
    tester,
  ) async {
    var layout = const IrisGlobeLayout();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: GlobeScope(
            layout: layout,
            change: (next) => layout = next,
            child: const Center(
              child: SizedBox.square(
                dimension: 300,
                child: GlobeScene(
                  active: true,
                  mode: Mode.rule,
                  region: 'SG',
                  delay: 40,
                  ink: Color(0xffffffff),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.drag(find.byType(GlobeScene), const Offset(60, 260));
    await tester.pump();
    expect(layout.centerLat, 52);
    expect(layout.centerLon, lessThan(108));
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'particle reversal keeps the same hit area and settles in reduced motion',
    (tester) async {
      Widget core(bool on, bool still) => MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: Center(
          child: ParticleCore(
            running: on,
            ink: const Color(0xffffffff),
            accent: const Color(0xff7fa6ae),
            emphasis: 0,
          ),
        ),
      );
      await tester.pumpWidget(core(false, false));
      await tester.pumpWidget(core(true, false));
      await tester.pump(const Duration(milliseconds: 240));
      await tester.pumpWidget(core(false, false));
      await tester.pump(const Duration(milliseconds: 90));
      await tester.pumpWidget(core(true, true));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(ParticleCore)), const Size.square(68));
      expect(tester.binding.transientCallbackCount, 0);
    },
  );
  test('center, antipode and sample density follow the camera', () {
    final view = GlobeView(108, 16);
    final center = view.project(globePoint(108, 16));
    expect(center.x, closeTo(0, 1e-9));
    expect(center.y, closeTo(0, 1e-9));
    expect(center.z, closeTo(1, 1e-9));
    expect(view.project(globePoint(-72, -16)).z, closeTo(-1, 1e-9));
    expect(
      GlobeDensity.sparse.dots.length,
      lessThan(GlobeDensity.standard.dots.length),
    );
    expect(GlobeDensity.dense.dots.where((p) => p.land), isNotEmpty);
  });
  test('texture identity includes viewport and camera', () {
    GlobeKey key(double lon, int px) => (
      longitude: lon,
      latitude: 16,
      density: GlobeDensity.standard,
      pixels: px,
      ink: 0xffffffff,
    );
    expect(key(108, 780), key(108, 780));
    expect(key(108, 780), isNot(key(109, 780)));
    expect(key(108, 390), isNot(key(108, 780)));
  });
  test('regional signatures use real great circle endpoints', () {
    expect(['SG', 'jp', 'HK', 'TW', 'XX'].map(Orbit.forRegion), Orbit.values);
    expect(globeRoute(null, false), isEmpty);
    for (final entry in irisCountries.entries) {
      final route = globeRoute(entry.key, true);
      expect(route, hasLength(45));
      expect(route.first.x, closeTo(localAnchor.x, 1e-9));
      expect(
        GlobeView(entry.value.$1, entry.value.$2).project(route.last).z,
        closeTo(1, 1e-9),
      );
    }
  });
  test('calibration round trip retains legacy slots and hidden anchors', () {
    final old = AppSettingProps.fromJson({
      'irisOverviewModules': ['M02:medium', 'future:s'],
    });
    expect(old.irisGlobeLayout, const IrisGlobeLayout());
    final compact = old.irisGlobeLayout.cycle('speed');
    expect(compact.level('speed'), 'compact');
    final changed = old.copyWith(
      irisGlobeLayout: compact
          .cycle('speed')
          .copyWith(
            preset: 'limb',
            centerLon: 138,
            centerLat: 18,
            dotDensity: 3,
            fogIntensity: .75,
          ),
    );
    final restored = AppSettingProps.fromJson(
      jsonDecode(jsonEncode(changed)) as Map<String, dynamic>,
    );
    expect(restored.irisGlobeLayout, changed.irisGlobeLayout);
    expect(restored.irisGlobeLayout.level('speed'), 'hidden');
    expect(restored.irisGlobeLayout.cycle('speed').level('speed'), 'full');
    expect(restored.irisOverviewModules, old.irisOverviewModules);
    expect(
      readSlots(restored.irisOverviewModules).single.module,
      IrisModule.speed,
    );
  });
}
