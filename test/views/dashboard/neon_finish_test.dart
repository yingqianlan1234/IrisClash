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
