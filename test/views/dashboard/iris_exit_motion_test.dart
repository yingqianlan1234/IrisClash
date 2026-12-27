import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/views/dashboard/iris_overview_bands.dart';
import 'package:fl_clash/views/dashboard/widgets/live_status_builtin.dart';
import 'package:fl_clash/views/dashboard/widgets/live_status_card.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets('confirmation labels never share a visible frame', (
    tester,
  ) async {
    final asking = AnimationController(
      vsync: tester,
      duration: const Duration(milliseconds: 200),
    );
    addTearDown(asking.dispose);
    await tester.pumpWidget(
      TestApp(
        wrapInProviderScope: true,
        locale: const Locale('en'),
        child: Center(
          child: SizedBox(
            width: 340,
            height: liveStatusCardHeight,
            child: LiveStatusDeckCard(
              status: const CoreLiveStatus(
                CoreStatus.connected,
                preview: 'test',
              ),
              asking: asking,
              confirming: true,
              onAsk: () {},
              onUnask: () {},
              expansion: kAlwaysDismissedAnimation,
              listOpen: false,
              onToggleList: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    double alpha(String label) {
      final text = find.text(label);
      expect(text, findsOneWidget);
      return tester
          .widgetList<Opacity>(
            find.ancestor(of: text, matching: find.byType(Opacity)),
          )
          .fold<double>(1, (value, layer) => value * layer.opacity);
    }

    asking.forward();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(alpha('Force restart'), greaterThan(0));
    expect(alpha('Restart'), 0);
    await tester.pump(const Duration(milliseconds: 100));
    expect(alpha('Force restart'), 0);
    expect(alpha('Restart'), greaterThan(0));
    asking.reverse();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(alpha('Force restart'), greaterThan(0));
    expect(alpha('Restart'), 0);
    await tester.pumpAndSettle();
  });

  testWidgets('exit changes leave one opaque label during rapid updates', (
    tester,
  ) async {
    final name = ValueNotifier('Alpha');
    addTearDown(name.dispose);
    await tester.pumpWidget(
      TestApp(
        wrapInProviderScope: true,
        child: Center(
          child: ValueListenableBuilder<String>(
            valueListenable: name,
            builder: (_, value, _) => IrisPrimaryExitCard(
              isDirect: false,
              groupTitle: 'Group',
              groupLabel: null,
              exit: value,
              exitLabel: null,
              delay: 42,
              onTap: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final next in ['Bravo', 'Charlie', 'Alpha']) {
      final old = name.value;
      name.value = next;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(find.text(old), findsNothing);
      final label = find.text(next);
      expect(label, findsOneWidget);
      final layers = find.ancestor(
        of: label,
        matching: find.byType(FadeTransition),
      );
      for (final fade in tester.widgetList<FadeTransition>(layers)) {
        expect(fade.opacity.value, 1);
      }
    }
  });
}
