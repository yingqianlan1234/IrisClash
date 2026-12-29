import 'package:fl_clash/features/connection/tracker_selection.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('only the current selection scrolls its own list', (
    tester,
  ) async {
    final selected = ValueNotifier<int?>(null);
    final pages = PageController();
    final list = ScrollController();
    addTearDown(selected.dispose);
    addTearDown(pages.dispose);
    addTearDown(list.dispose);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: PageView(
            controller: pages,
            allowImplicitScrolling: true,
            children: [
              const SizedBox.expand(),
              TrackerSelection(
                selected: selected,
                onSelect: (_) {},
                child: SingleChildScrollView(
                  controller: list,
                  child: Column(
                    children: [
                      const SizedBox(height: 1000),
                      TrackerSelected(
                        id: 7,
                        builder: (_, active) => SizedBox(
                          height: 48,
                          child: Text(active ? 'selected' : 'idle'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    selected.value = 7;
    selected.value = null;
    await tester.pumpAndSettle();
    expect(list.offset, 0);
    selected.value = 7;
    await tester.pump();
    expect(list.offset, list.position.maxScrollExtent);
    expect(list.offset, greaterThan(0));
    await tester.pumpAndSettle();
    expect(pages.page, 0);
    expect(find.text('selected', skipOffstage: false), findsOneWidget);
  });
}
