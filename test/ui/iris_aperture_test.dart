import 'dart:math' as math;

import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

void main() {
  testWidgets('mark opens six blades and enlarges the centered core', (
    tester,
  ) async {
    Future<CustomPainter> show(bool active, {bool reduce = false}) async {
      await tester.pumpWidget(
        TestApp(
          child: MediaQuery(
            data: MediaQueryData(disableAnimations: reduce),
            child: Center(child: IrisApertureMark(active: active, size: 50)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final paint = find.descendant(
        of: find.byType(IrisApertureMark),
        matching: find.byType(CustomPaint),
      );
      expect(tester.getSize(paint), const Size.square(34));
      return tester.widget<CustomPaint>(paint).painter!;
    }

    void check(
      CustomPainter painter, {
      required double radius,
      required double rotation,
      required double alpha,
    }) {
      final canvas = TestRecordingCanvas();
      painter.paint(canvas, const Size(60, 48));
      final calls = canvas.invocations.map((entry) => entry.invocation);
      final circles = calls.where((call) => call.memberName == #drawCircle);
      expect(circles, hasLength(2));
      final outer = circles.first.positionalArguments;
      expect(outer.first, const Offset(30, 24));
      expect(outer[1], 18);
      expect((outer.last as Paint).strokeWidth, 3);
      expect(calls.where((call) => call.memberName == #drawLine), hasLength(6));
      expect(
        calls
            .singleWhere((call) => call.memberName == #rotate)
            .positionalArguments
            .single,
        closeTo(rotation, 1e-6),
      );
      final core = circles.last.positionalArguments;
      expect(core.first, outer.first);
      expect(core[1], closeTo(radius, 1e-6));
      expect((core.last as Paint).color.a, closeTo(alpha, 0.005));
    }

    final closed = await show(false);
    check(closed, radius: 2.42, rotation: 0, alpha: 0.45);
    expect((await show(false)).shouldRepaint(closed), isFalse);
    final open = await show(true);
    expect(open.shouldRepaint(closed), isTrue);
    check(open, radius: 4.4, rotation: math.pi / 4, alpha: 1);
    check(
      await show(false, reduce: true),
      radius: 2.42,
      rotation: 0,
      alpha: 0.45,
    );
  });

  testWidgets('button presses, releases and uses the supplied active color', (
    tester,
  ) async {
    var taps = 0;
    const accent = Color(0xFF324F65);
    Future<void> show(bool active, {bool reduce = false}) => tester.pumpWidget(
      TestApp(
        child: MediaQuery(
          data: MediaQueryData(disableAnimations: reduce),
          child: Center(
            child: IrisApertureButton(
              active: active,
              activeColor: accent,
              size: 64,
              semanticLabel: 'Connect',
              onTap: () => taps++,
            ),
          ),
        ),
      ),
    );
    final button = find.byType(IrisApertureButton);
    double scale() => tester
        .widget<AnimatedScale>(
          find.descendant(of: button, matching: find.byType(AnimatedScale)),
        )
        .scale;
    await show(false);
    expect(tester.getSize(button), const Size.square(64));
    final gesture = await tester.startGesture(tester.getCenter(button));
    await tester.pump(const Duration(milliseconds: 200));
    expect(scale(), 0.93);
    await gesture.up();
    await tester.pump();
    expect(taps, 1);
    expect(scale(), 1);
    await show(true);
    await tester.pumpAndSettle();
    final box = tester.widget<DecoratedBox>(
      find.descendant(of: button, matching: find.byType(DecoratedBox)),
    );
    expect((box.decoration as ShapeDecoration).color, accent);
    await show(false, reduce: true);
    expect(scale(), 1);
  });
}
