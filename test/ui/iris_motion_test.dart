import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

void main() {
  test('row delay is capped and spring settles after overshoot', () {
    expect(IrisMotion.row(-1).transform(0.1), greaterThan(0));
    expect(IrisMotion.row(4).transform(0.25), 0);
    expect(IrisMotion.row(10).transform(0.26), greaterThan(0));
    expect(IrisMotion.spring.transform(0.61), closeTo(1.0098, 0.0001));
    expect(IrisMotion.spring.transform(1), 1);
  });

  testWidgets('rail centers the marker in the selected segment', (
    tester,
  ) async {
    Future<void> show(int index, int count) => tester.pumpWidget(
      TestApp(
        child: Center(
          child: IrisRail(
            index: index,
            count: count,
            child: const SizedBox(width: 300, height: 40),
          ),
        ),
      ),
    );
    final rail = find.byType(IrisRail);
    final marker = find.descendant(of: rail, matching: find.byType(ColoredBox));
    double offset() => tester.getCenter(marker).dx - tester.getTopLeft(rail).dx;
    await show(0, 0);
    expect(marker, findsNothing);
    await show(0, 1);
    expect(offset(), 150);
    expect(tester.getSize(marker), const Size(32, 2));
    await show(0, 3);
    await tester.pumpAndSettle();
    expect(offset(), closeTo(50, 0.01));
    await show(2, 3);
    await tester.pump(IrisMotion.peer);
    await tester.pumpAndSettle();
    expect(offset(), closeTo(250, 0.01));
  });
}
