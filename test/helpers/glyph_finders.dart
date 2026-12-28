import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/iris_controls.dart';
import 'package:fl_clash/ui/iris_theme.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart';

extension GlyphFinders on CommonFinders {
  Finder byGlyph(Glyph glyph) => byWidgetPredicate(
    (widget) => widget is GlyphIcon && widget.glyph == glyph,
    description: 'GlyphIcon($glyph)',
  );

  Finder widgetWithGlyph(Type widgetType, Glyph glyph) =>
      ancestor(of: byGlyph(glyph), matching: byType(widgetType));
}

void expectVariedGlyphSections(
  List<int> lengths, {
  Set<Glyph> hidden = const {},
}) {
  const style = ListLeadingStyle(toneOf: glyphToneOf, child: SizedBox.shrink());
  final sections = <List<GlyphTone>>[];
  for (final element in find.byType(ListRow).evaluate()) {
    final row = element.widget as ListRow;
    final position = element
        .getInheritedWidgetOfExactType<ItemPositionProvider>()
        ?.position;
    if (position == ItemPosition.start ||
        position == ItemPosition.startAndEnd) {
      sections.add([]);
    }
    if (style.apply(row.leading) case GlyphBadge(
      :final glyph,
      :final tone,
    ) when position != null && !hidden.contains(glyph)) {
      sections.last.add(tone);
    }
  }
  final long = sections.where((rows) => rows.length >= 3);
  expect(long.map((rows) => rows.length), lengths);
  final variants = <GlyphTone>[];
  for (final rows in long) {
    final tones = rows.toSet();
    expect(tones.length, greaterThanOrEqualTo(2), reason: rows.toString());
    if (tones.length == 2) {
      variants.addAll(
        tones.where((tone) => rows.indexOf(tone) == rows.lastIndexOf(tone)),
      );
    }
  }
  if (variants.length > 1) {
    expect(
      variants.toSet().length,
      greaterThanOrEqualTo(2),
      reason: 'Vary the accent between sections',
    );
  }
}

void expectIrisSection(
  WidgetTester tester,
  Glyph anchor,
  List<Glyph> expected,
) {
  final sheet = find.widgetWithGlyph(IrisGlazedSheet, anchor);
  final wells = find.descendant(of: sheet, matching: find.byType(IrisIconWell));
  expect(
    tester.widgetList<IrisIconWell>(wells).map((well) => well.glyph),
    expected,
  );
}

void expectIrisDivider(WidgetTester tester, Finder title) {
  final sheet = find.ancestor(
    of: title,
    matching: find.byType(IrisGlazedSheet),
  );
  final line = find.descendant(
    of: find
        .descendant(of: sheet, matching: find.byType(IrisSheetDivider))
        .first,
    matching: find.byType(ColoredBox),
  );
  expect(tester.getTopLeft(line).dx, tester.getTopLeft(title).dx);
  expect(tester.getSize(line).height, 1);
  expect(
    tester.widget<ColoredBox>(line).color,
    tester.element(line).colorScheme.irisLineHairline,
  );
}
