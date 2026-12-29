import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/views/dashboard/globe_geometry.dart';
import 'package:fl_clash/views/dashboard/globe_scene.dart';
import 'package:fl_clash/views/dashboard/globe_texture.dart';
import 'package:fl_clash/views/dashboard/particle_core.dart';
import 'package:flutter/gestures.dart' as gestures;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Trace extends Fake implements Canvas {
  final images = <ui.Image>[];
  final alphas = <double>[];
  final buffers = <ByteBuffer>[];

  @override
  void drawImageRect(ui.Image image, Rect src, Rect dst, Paint paint) {
    images.add(image);
    alphas.add(paint.color.a);
  }

  @override
  void drawRawPoints(ui.PointMode mode, Float32List points, Paint paint) {
    buffers.add(points.buffer);
    alphas.add(paint.color.a);
  }

  @override
  void save() {}
  @override
  void scale(double sx, [double? sy]) {}
  @override
  void restore() {}
}

const _tick = Duration(milliseconds: 8);

Widget _scene(String region, {int delay = 30, double side = 320}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: const MediaQueryData(devicePixelRatio: 4),
        child: Center(
          child: SizedBox.square(
            dimension: side,
            child: GlobeScene(
              active: true,
              mode: Mode.rule,
              region: region,
              delay: delay,
              ink: const Color(0xffffffff),
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('settled track ignores flow and equivalent scene updates', (
    tester,
  ) async {
    await tester.pumpWidget(_scene('SG'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final dots = find.byType(GlobeTexture);
    expect(tester.widget<GlobeTexture>(dots).texture.pixels, 1088);
    expect(
      find.ancestor(of: dots, matching: find.byType(Opacity)),
      findsNothing,
    );
    CustomPainter painter(Key key) =>
        tester.widget<CustomPaint>(find.byKey(key)).painter!;
    const trackKey = ValueKey('globe-track');
    const orbitKey = ValueKey(GlobeLink.normal);
    final track = painter(trackKey), orbit = painter(orbitKey);
    var tracks = 0, effects = 0;
    void line() => tracks++;
    void light() => effects++;
    track.addListener(line);
    orbit.addListener(light);
    for (var i = 0; i < 8; i++) {
      await tester.pump(_tick);
    }
    expect(tracks, 0);
    expect(effects, 8);
    track.removeListener(line);
    orbit.removeListener(light);
    await tester.pumpWidget(_scene('SG'));
    expect(painter(trackKey).shouldRepaint(track), isFalse);
    expect(painter(orbitKey).shouldRepaint(orbit), isFalse);
    await tester.pumpWidget(_scene('SG', delay: GlobeMotion.slowDelay));
    expect(painter(trackKey).shouldRepaint(track), isTrue);
    expect(painter(orbitKey).shouldRepaint(orbit), isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('resizing updates the physical texture size', (tester) async {
    await tester.pumpWidget(_scene('SG'));
    GlobeTexture globe() =>
        tester.widget<GlobeTexture>(find.byType(GlobeTexture));
    final view = globe().view;
    expect(view.value.pixels, 1088);
    await tester.pumpWidget(_scene('SG', side: 350));
    expect(globe().view, same(view));
    expect(globe().texture.pixels, 1208);
    expect(view.value.pixels, 1208);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('turn, drag and coast publish every changed camera', (
    tester,
  ) async {
    await tester.pumpWidget(_scene('SG'));
    final view = tester.widget<GlobeTexture>(find.byType(GlobeTexture)).view;
    var updates = 0;
    void count() => updates++;
    view.addListener(count);
    await tester.pumpWidget(_scene('JP'));
    await tester.pump();
    Future<void> checkTicks([VoidCallback? move]) async {
      updates = 0;
      for (var i = 0; i < 4; i++) {
        move?.call();
        await tester.pump(_tick);
        expect(view.value.density, GlobeDensity.standard);
        expect(view.value.pixels, 1088);
      }
      expect(updates, 4);
    }

    await checkTicks();
    final drag = tester.widget<GestureDetector>(
      find.ancestor(
        of: find.byType(GlobeTexture),
        matching: find.byType(GestureDetector),
      ),
    );
    drag.onHorizontalDragStart!(DragStartDetails());
    await checkTicks(
      () => drag.onHorizontalDragUpdate!(
        DragUpdateDetails(
          delta: const Offset(2, 0),
          globalPosition: Offset.zero,
        ),
      ),
    );
    drag.onHorizontalDragEnd!(
      DragEndDetails(
        velocity: const gestures.Velocity(pixelsPerSecond: Offset(500, 0)),
      ),
    );
    await tester.pump();
    await checkTicks();
    view.removeListener(count);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(
      view.value,
      tester.widget<GlobeTexture>(find.byType(GlobeTexture)).texture,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('particle ticks pause for vertical scrolling and resume', (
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
                ParticleCore(
                  running: true,
                  ink: Color(0xffffffff),
                  accent: Color(0xff7fa6ae),
                  emphasis: 0,
                ),
                SizedBox(height: 1000),
              ],
            ),
          ),
        ),
      ),
    );
    final painter = tester
        .widget<CustomPaint>(
          find.descendant(
            of: find.byType(ParticleCore),
            matching: find.byType(CustomPaint),
          ),
        )
        .painter!;
    var ticks = 0;
    void count() => ticks++;
    painter.addListener(count);
    Future<int> signals() async {
      ticks = 0;
      for (var i = 0; i < 8; i++) {
        await tester.pump(_tick);
      }
      return ticks;
    }

    expect(await signals(), 8);
    final gesture = await tester.startGesture(const Offset(200, 400));
    await gesture.moveBy(const Offset(0, -50));
    await tester.pump();
    await gesture.moveBy(const Offset(0, -50));
    await tester.pump();
    expect(await signals(), 0);
    await gesture.up();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(await signals(), 8);
    painter.removeListener(count);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'dots draw live until the camera matches and only bloom fades in',
    (tester) async {
      GlobeKey key(int pixels, {double longitude = 108}) => (
        longitude: longitude,
        latitude: 16,
        density: GlobeDensity.sparse,
        pixels: pixels,
        ink: 0xffffffff,
      );
      final view = ValueNotifier(key(1024));
      addTearDown(view.dispose);
      Widget texture() =>
          GlobeTexture(texture: view.value, view: view, opacity: .5);
      _Trace paint() {
        final trace = _Trace();
        tester
            .widget<CustomPaint>(find.byType(CustomPaint))
            .painter!
            .paint(trace, const Size.square(320));
        return trace;
      }

      Future<List<ui.Image>> baked(int side) async {
        for (var i = 0; i < 100; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)),
          );
          await tester.pump();
          final trace = paint();
          if (trace.images.isNotEmpty && trace.images.last.width == side) {
            expect(trace.buffers, isEmpty);
            expect(trace.alphas, [0, closeTo(.5, .005)]);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 75));
            final halfway = paint();
            expect(halfway.images, trace.images);
            expect(halfway.alphas, [closeTo(.25, .005), closeTo(.5, .005)]);
            await tester.pump(const Duration(milliseconds: 75));
            final settled = paint();
            expect(settled.images, trace.images);
            expect(settled.buffers, isEmpty);
            expect(settled.alphas, everyElement(closeTo(.5, .005)));
            return settled.images;
          }
        }
        fail('No baked image at $side');
      }

      await tester.pumpWidget(texture());
      final first = paint();
      expect(first.images, isEmpty);
      expect(first.buffers, isNotEmpty);
      expect(first.alphas, everyElement(lessThanOrEqualTo(.45)));
      expect(paint().buffers, first.buffers);
      final old = await baked(1024);
      expect(old.map((image) => image.width), [192, 1024]);
      view.value = key(1024, longitude: 109);
      final moving = paint();
      expect(moving.images, isEmpty);
      expect(moving.buffers, isNotEmpty);
      expect(moving.alphas, everyElement(lessThanOrEqualTo(.45)));
      view.value = key(1024);
      final aligned = paint();
      expect(aligned.images, old);
      expect(aligned.alphas, [0, closeTo(.5, .005)]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 75));
      expect(paint().alphas.first, closeTo(.25, .005));
      view.value = key(320);
      await tester.pumpWidget(texture());
      final resizing = paint();
      expect(resizing.images, isEmpty);
      expect(resizing.buffers, isNotEmpty);
      expect(resizing.alphas, everyElement(lessThanOrEqualTo(.45)));
      view.value = key(400);
      await tester.pumpWidget(texture());
      final current = await baked(400);
      expect(current.map((image) => image.width), [192, 400]);
      expect(old.every((image) => image.debugDisposed), isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(current.every((image) => image.debugDisposed), isTrue);
    },
  );
}
