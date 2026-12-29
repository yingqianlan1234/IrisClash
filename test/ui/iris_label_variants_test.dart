import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

void main() {
  test('labels compare by ordered regions and preserve blank input', () {
    const raw = '🇯🇵 🇺🇸 🇯🇵 Tokyo';
    final label = parseIrisLabel(raw);
    final copy = parseIrisLabel(raw);
    expect(label.regions, ['JP', 'US']);
    expect(label, copy);
    expect(label.hashCode, copy.hashCode);
    expect(
      label,
      isNot(
        const IrisLabelData(raw: raw, text: 'Tokyo', regions: ['US', 'JP']),
      ),
    );
    expect(
      label,
      isNot(
        const IrisLabelData(
          raw: raw,
          text: 'Tokyo',
          regions: ['JP', 'US'],
          fallbackToRaw: true,
        ),
      ),
    );
    expect(extractIrisRegionCode(raw), 'JP');
    expect(extractIrisRegionCode('Tokyo'), isNull);
    expect(parseIrisLabel('  '), const IrisLabelData(raw: '  ', text: ''));
  });

  testWidgets('inverted badges use the selection color and can move inline', (
    tester,
  ) async {
    const name = '🇯🇵 🇺🇸 Tokyo';
    await tester.pumpWidget(
      const TestApp(child: Center(child: IrisNameText(name, inverted: true))),
    );
    final badge = find.byType(IrisRegionBadge).first;
    final fg = tester.element(badge).colorScheme.irisSelectedFg;
    expect(tester.widget<Text>(find.text('JP')).style?.color, fg);
    expect(tester.widget<Text>(find.text('Tokyo')).style?.color, fg);
    final box = tester.widget<DecoratedBox>(
      find.descendant(of: badge, matching: find.byType(DecoratedBox)),
    );
    final decoration = box.decoration as ShapeDecoration;
    expect(decoration.color, fg.withValues(alpha: 0.12));
    expect(
      (decoration.shape as OutlinedBorder).side.color,
      fg.withValues(alpha: 0.45),
    );
    await tester.pumpWidget(
      const TestApp(
        child: Center(child: IrisNameText(name, showBadge: false, maxLines: 2)),
      ),
    );
    expect(find.byType(IrisRegionBadge), findsNothing);
    expect(tester.widget<Text>(find.text('JP·US Tokyo')).maxLines, 2);
  });
}
