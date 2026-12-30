import 'dart:ui' show PointerDeviceKind;

import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('desktop veil ignores glass and window tint in $brightness', (
      tester,
    ) async {
      final progress = IrisHeaderProgress();
      addTearDown(progress.dispose);
      await tester.pumpWidget(
        TestApp(
          theme: ThemeData(brightness: brightness),
          child: LiquidGlassScope(
            enabled: true,
            child: IrisHeaderVeil(
              bar: 48,
              mobile: false,
              opacity: .1,
              progress: progress,
            ),
          ),
        ),
      );
      final veil = find.byType(IrisHeaderVeil);
      final scheme = tester.element(veil).colorScheme;
      expect(scheme.brightness, brightness);
      expect(
        find.descendant(of: veil, matching: find.byType(BackdropFilter)),
        findsNothing,
      );
      final box = tester.widget<DecoratedBox>(
        find.descendant(of: veil, matching: find.byType(DecoratedBox)),
      );
      final gradient =
          (box.decoration as BoxDecoration).gradient! as LinearGradient;
      expect(gradient.colors, [
        for (final a in [.98, .88, .45, 0.0])
          scheme.irisCanvas.withValues(alpha: a),
      ]);
    });
  }

  testWidgets('sheet closes from either the default icon or custom label', (
    tester,
  ) async {
    await tester.pumpWidget(
      const TestApp(
        wrapInProviderScope: true,
        child: Center(child: Text('Home')),
      ),
    );
    for (final label in <String?>[null, 'Done']) {
      final result = showIrisBottomSheet<String>(
        context: tester.element(find.text('Home')),
        title: 'Settings',
        closeLabel: label,
        builder: (_) => const Text('Options'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Options'), findsOneWidget);
      final close = label == null ? find.byType(GlyphIcon) : find.text(label);
      await tester.tap(
        find.descendant(of: find.byType(IrisBottomSheet), matching: close),
      );
      await tester.pumpAndSettle();
      expect(find.byType(IrisBottomSheet), findsNothing);
      expect(await result, isNull);
    }
  });

  testWidgets('nav highlights hovered tabs and remeasures added destinations', (
    tester,
  ) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    const tabs = [
      IrisTopNavDestination(label: 'Overview', glyph: AppGlyphs.dashboard),
      IrisTopNavDestination(label: 'Nodes', glyph: AppGlyphs.proxies),
    ];
    final selections = <int>[];
    Future<void> show(int count, int selected) async {
      await tester.pumpWidget(
        TestApp(
          child: Center(
            child: SizedBox(
              height: irisTopNavHeight,
              child: IrisTopNavStrip(
                destinations: tabs.take(count).toList(),
                selectedIndex: selected,
                onSelected: selections.add,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final strip = find.byType(IrisTopNavStrip);
    final indicator = find.descendant(
      of: strip,
      matching: find.byType(AnimatedPositioned),
    );
    await show(1, 0);
    expect(
      tester.getCenter(indicator).dx,
      closeTo(tester.getCenter(find.text('Overview')).dx, 0.01),
    );
    await show(2, 0);
    final nodes = find.text('Nodes');
    final scheme = tester.element(nodes).colorScheme;
    expect(tester.widget<Text>(nodes).style?.color, scheme.irisInk2);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(nodes));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(nodes).style?.color, scheme.irisInk1);
    final box = tester.widget<DecoratedBox>(
      find.ancestor(of: nodes, matching: find.byType(DecoratedBox)).first,
    );
    expect(
      (box.decoration as ShapeDecoration).color,
      scheme.onSurface.withValues(alpha: 0.05),
    );
    await tester.tap(nodes);
    expect(selections, [1]);
    await show(2, 1);
    expect(
      tester.getCenter(indicator).dx,
      closeTo(tester.getCenter(nodes).dx, 0.01),
    );
    expect(tester.widget<Text>(nodes).style?.color, scheme.irisAccent);
  });

  testWidgets(
    'header overlay tracks scroll progress while disabled and re-enabled',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      Future<void> pump({required bool enabled}) async {
        await tester.pumpWidget(
          TestApp(
            child: IrisHeaderOverlay(
              enabled: enabled,
              header: enabled ? const SizedBox.shrink() : null,
              child: SingleChildScrollView(
                controller: controller,
                child: const SizedBox(width: double.infinity, height: 1200),
              ),
            ),
          ),
        );
      }

      double progress() => tester
          .widget<IrisHeaderVeil>(find.byType(IrisHeaderVeil))
          .progress
          .value;

      await pump(enabled: true);
      expect(progress(), 0);

      controller.jumpTo(100);
      await tester.pump();
      expect(progress(), 1);

      await pump(enabled: false);
      expect(find.byType(IrisHeaderVeil), findsNothing);

      controller.jumpTo(0);
      await tester.pump();

      await pump(enabled: true);
      expect(progress(), 0);

      await pump(enabled: false);
      controller.jumpTo(100);
      await tester.pump();

      await pump(enabled: true);
      expect(progress(), 1);
    },
  );
}
