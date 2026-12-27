import 'package:fl_clash/common/constant.dart';
import 'package:fl_clash/models/config.dart';
import 'package:fl_clash/plugins/battery.dart';
import 'package:fl_clash/views/dashboard/iris_board.dart';
import 'package:fl_clash/views/dashboard/globe_calibration.dart';
import 'package:fl_clash/views/dashboard/globe_geometry.dart';
import 'package:fl_clash/views/dashboard/globe_texture.dart';
import 'package:flutter/services.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/views/dashboard/globe_scene.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Trace extends Fake implements Canvas {
  final arcs = <Rect>[];
  int lines = 0;
  @override
  void save() {}
  @override
  void restore() {}
  @override
  void translate(double dx, double dy) {}
  @override
  void scale(double sx, [double? sy]) {}
  @override
  void drawCircle(Offset c, double radius, Paint paint) {}
  @override
  void drawOval(Rect rect, Paint paint) {}
  @override
  void drawLine(Offset a, Offset b, Paint paint) {
    lines++;
  }

  @override
  void drawArc(
    Rect rect,
    double start,
    double sweep,
    bool center,
    Paint paint,
  ) {
    arcs.add(rect);
  }
}

void main() {
  testWidgets('horizon buoys follow the left arc clear of the globe', (
    tester,
  ) async {
    for (final width in [340.0, 760.0]) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: width,
              height: 320,
              child: const HorizonBuoys(
                heading: SizedBox(width: double.infinity, height: 50),
                modes: SizedBox(width: double.infinity, height: 36),
                destination: SizedBox(width: double.infinity, height: 58),
                power: SizedBox.square(dimension: 68),
              ),
            ),
          ),
        ),
      );
      Rect box(String name) =>
          tester.getRect(find.byKey(ValueKey('horizon-$name')));
      final bounds = tester.getRect(find.byType(HorizonBuoys));
      final globe = HorizonGeometry(Size(width + 24, 276));
      final rim = bounds.center.dx + globe.shift - globe.radius;
      expect(box('status').left, greaterThan(box('mode').left));
      expect(box('mode').left, greaterThan(box('exit').left));
      expect(box('power').left, greaterThan(box('exit').left));
      final rows = ['status', 'mode', 'exit', 'power'].map(box).toList();
      for (final (i, row) in rows.indexed) {
        expect(row.right, lessThanOrEqualTo(rim - 12));
        if (i > 0) expect(row.top, greaterThan(rows[i - 1].bottom));
      }
    }
  });
  test('SG label clears the projected route and both beacons', () {
    for (final global in [false, true]) {
      for (final camera in [GlobeView(108, 16), GlobeView(138, 18)]) {
        final route = globeRoute('SG', global);
        final label = Rect.fromCenter(
          center: globeLabelOffset(camera, route, 390),
          width: 22,
          height: 16,
        ).inflate(4);
        for (final dot in route) {
          final p = camera.project(dot);
          expect(label.contains(Offset(184 * p.x, 184 * p.y)), isFalse);
        }
      }
    }
  });

  testWidgets(
    'Android saver freezes the globe and keeps configured density',
    (tester) async {
      const channel = EventChannel('$packageName/battery/saver');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      late MockStreamHandlerEventSink events;
      messenger.setMockStreamHandler(
        channel,
        MockStreamHandler.inline(
          onListen: (_, sink) {
            events = sink;
            sink.success(true);
          },
          onCancel: (_) {},
        ),
      );
      addTearDown(() => messenger.setMockStreamHandler(channel, null));
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(),
            child: StreamBuilder<bool>(
              stream: BatteryOptimization.instance.powerSaver,
              builder: (_, snapshot) => GlobeScope(
                light: globeLightMode(8, snapshot.data),
                layout: const IrisGlobeLayout(),
                change: null,
                child: const Center(
                  child: SizedBox.square(
                    dimension: 240,
                    child: GlobeScene(
                      active: true,
                      mode: Mode.rule,
                      region: 'SG',
                      delay: null,
                      ink: Color(0xffffffff),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      GlobeTexture globe() =>
          tester.widget<GlobeTexture>(find.byType(GlobeTexture));
      bool light() => tester.widget<GlobeScope>(find.byType(GlobeScope)).light;
      expect(light(), isTrue);
      expect(globe().texture.density, GlobeDensity.standard);
      final longitude = globe().view.value.longitude;
      await tester.pump(const Duration(seconds: 4));
      expect(globe().view.value.longitude, longitude);
      events.success(false);
      await tester.pump();
      await tester.pump();
      expect(light(), isFalse);
      expect(globe().texture.density, GlobeDensity.standard);
      var signals = 0;
      final orbit = tester
          .widget<CustomPaint>(find.byKey(const ValueKey(GlobeLink.normal)))
          .painter!;
      void count() => signals++;
      orbit.addListener(count);
      await tester.pump(const Duration(seconds: 4));
      expect(signals, greaterThan(0));
      orbit.removeListener(count);
      expect(globeLightMode(4, false), isTrue);
      expect(globeLightMode(8, null), isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test('a retry takes precedence over a stale probe', () {
    expect(
      globeLink(active: true, retrying: true, connected: false, probing: true),
      GlobeLink.reconnecting,
    );
    expect(
      globeLink(active: false, retrying: true, connected: false, probing: true),
      GlobeLink.normal,
    );
  });
  test('probing requires a live link', () {
    for (final connected in [true, false]) {
      expect(
        globeLink(
          active: true,
          retrying: false,
          connected: connected,
          probing: true,
        ),
        connected ? GlobeLink.probing : GlobeLink.normal,
      );
    }
  });
  testWidgets('retry sweep and dashed track switch to a local probe arc', (
    tester,
  ) async {
    Future<_Trace> render(GlobeLink link) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Center(
              child: SizedBox.square(
                dimension: 390,
                child: GlobeScene(
                  active: true,
                  mode: Mode.rule,
                  region: 'SG',
                  delay: -1,
                  link: link,
                  ink: const Color(0xffffffff),
                ),
              ),
            ),
          ),
        ),
      );
      final layer = tester.widget<CustomPaint>(find.byKey(ValueKey(link)));
      final trace = _Trace();
      final track = tester.widget<CustomPaint>(
        find.byKey(const ValueKey('globe-track')),
      );
      track.painter!.paint(trace, const Size.square(390));
      layer.painter!.paint(trace, const Size.square(390));
      return trace;
    }

    final retry = await render(GlobeLink.reconnecting);
    expect(retry.arcs.map((r) => r.height), [378, 368]);
    expect(retry.lines, greaterThan(0));
    final probe = await render(GlobeLink.probing);
    expect(probe.arcs.single.width, 48);
    expect(probe.lines, greaterThan(retry.lines));
    expect((await render(GlobeLink.normal)).arcs, isEmpty);
  });
}
