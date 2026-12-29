import 'dart:async';

import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';
import '../helpers/host_scaffold.dart';

void main() {
  testWidgets('a bar button of a resizing sheet rides its page', (
    tester,
  ) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    Widget sheetPage(int depth, double height) => SizedBox(
      height: height,
      child: Scaffold(
        title: 'Page $depth',
        iconActions: [
          IconButtonData(
            glyph: AppGlyphs.sync,
            tooltip: 'Sync$depth',
            onPressed: () {},
          ),
        ],
        body: const SizedBox.expand(),
      ),
    );
    await tester.pumpWidget(
      TestApp(
        wrapInProviderScope: true,
        child: SheetProvider(
          type: SheetType.bottomSheet,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: PagedSheet(
              child: SheetPagesNavigator(
                key: navigatorKey,
                onGenerateInitialRoutes: (_, _) => [
                  PagedSheetRoute<void>(builder: (_) => sheetPage(1, 200)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Offset centerInSheet() =>
        tester.getCenter(find.byTooltip('Sync1')) -
        tester.getTopLeft(
          find.ancestor(
            of: find.byTooltip('Sync1'),
            matching: find.byType(Scaffold),
          ),
        );
    final rest = centerInSheet();

    navigatorKey.currentState!.push(
      PagedSheetRoute<void>(builder: (_) => sheetPage(2, 450)),
    );
    for (var frame = 0; frame < 12; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(centerInSheet(), rest);
    }
    await tester.pumpAndSettle();

    navigatorKey.currentState!.pop();
    await tester.pump();
    for (var frame = 0; frame < 12; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(centerInSheet(), rest);
    }
    await tester.pumpAndSettle();
    expect(centerInSheet(), rest);
    expect(tester.takeException(), isNull);
  });

  Future<BuildContext> openSheet(WidgetTester tester, Widget page) async {
    late BuildContext home;
    await tester.pumpWidget(
      TestApp(
        wrapInProviderScope: true,
        child: Builder(
          builder: (context) {
            home = context;
            return const HostScaffold();
          },
        ),
      ),
    );
    unawaited(
      showSheet<void>(
        context: home,
        props: nestedPagedSheetProps,
        builder: (_) => NestedPagedSheet(builder: (_) => page),
      ),
    );
    return home;
  }

  testWidgets('bar buttons of a floating sheet keep their size and place '
      'after a push', (tester) async {
    setTestView(tester, const Size(400, 800));
    Widget sheetPage(int depth, {bool group = false}) => Scaffold(
      title: 'Page $depth',
      iconActions: [
        IconButtonData(
          glyph: AppGlyphs.sync,
          tooltip: 'Sync$depth',
          onPressed: () {},
        ),
        if (group)
          IconButtonData(
            glyph: AppGlyphs.addCircle,
            tooltip: 'Add$depth',
            onPressed: () {},
          ),
      ],
      body: const SizedBox(height: 200),
    );
    await openSheet(tester, sheetPage(1));
    await tester.pumpAndSettle();
    final rest = tester.getRect(find.byTooltip('Sync1'));
    expect(rest.width, lessThan(tester.getSize(find.byTooltip('Sync1')).width));
    final pages = tester.state<NavigatorState>(
      find.byType(SheetPagesNavigator),
    );

    pages.push(PagedSheetRoute<void>(builder: (_) => sheetPage(2)));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byTooltip('Sync2')), rectMoreOrLessEquals(rest));

    // A group the lift laid out at its shrunken size overflowed.
    pages.push(
      PagedSheetRoute<void>(builder: (_) => sheetPage(3, group: true)),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a bar button of a sheet closing mid-pop stays in the sheet', (
    tester,
  ) async {
    Widget sheetPage(int depth) => Scaffold(
      title: 'Page $depth',
      iconActions: [
        IconButtonData(
          glyph: depth.isEven ? AppGlyphs.sync : AppGlyphs.addCircle,
          tooltip: 'Sync$depth',
          onPressed: () {},
        ),
      ],
      body: const SizedBox(height: 200),
    );
    final home = await openSheet(tester, sheetPage(1));
    await tester.pumpAndSettle();
    final sheetPages = tester.state<NavigatorState>(
      find.byType(SheetPagesNavigator),
    );
    double offsetInSheet() =>
        tester.getCenter(find.byTooltip('Sync1', skipOffstage: false)).dy -
        tester.getTopLeft(find.byType(PagedSheet)).dy;
    final rest = offsetInSheet();
    sheetPages.push(PagedSheetRoute<void>(builder: (_) => sheetPage(2)));
    await tester.pumpAndSettle();

    sheetPages.pop();
    for (var frame = 0; frame < 22; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    Navigator.of(home).pop();
    for (var frame = 0; frame < 12; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(offsetInSheet(), moreOrLessEquals(rest));
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
