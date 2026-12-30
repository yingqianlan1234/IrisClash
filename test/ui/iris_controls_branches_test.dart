import 'dart:ui' show PointerDeviceKind;

import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

void main() {
  testWidgets('switch requests the opposite value and dims when disabled', (
    tester,
  ) async {
    final changes = <bool>[];
    Future<void> show(bool value, {bool enabled = true}) async {
      await tester.pumpWidget(
        TestApp(
          child: Center(
            child: IrisDetentSwitch(
              value: value,
              onChanged: enabled ? changes.add : null,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final control = find.byType(IrisDetentSwitch);
    final parts = find.descendant(
      of: control,
      matching: find.byType(AnimatedContainer),
    );
    await show(false);
    final left = tester.getCenter(parts.last).dx;
    await tester.tap(control);
    expect(changes, [true]);
    await show(true);
    expect(tester.getCenter(parts.last).dx, greaterThan(left));
    await tester.tap(control);
    expect(changes, [true, false]);
    await show(true, enabled: false);
    final track =
        tester.widget<AnimatedContainer>(parts.first).decoration!
            as ShapeDecoration;
    final dim = tester
        .element(control)
        .colorScheme
        .irisAccent
        .withValues(alpha: 0.45);
    expect(track.color, dim);
    expect((track.shape as OutlinedBorder).side.color, dim);
    await tester.tap(control);
    expect(changes, [true, false]);
  });

  testWidgets('press overrides row hover until release', (tester) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    var taps = 0;
    await tester.pumpWidget(
      TestApp(
        child: Center(
          child: IrisGlazedSheet(
            children: [
              IrisListRow(title: const Text('Profile'), onTap: () => taps++),
              IrisListRow(title: const Text('Rules'), onTap: () => taps++),
            ],
          ),
        ),
      ),
    );
    final row = find.byType(IrisListRow).first;
    final scheme = tester.element(row).colorScheme;
    final point = tester.getCenter(row);
    Color? background() {
      final container = tester.widget<AnimatedContainer>(
        find.descendant(of: row, matching: find.byType(AnimatedContainer)),
      );
      return (container.decoration as BoxDecoration).color;
    }

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(point);
    await tester.pumpAndSettle();
    expect(background(), scheme.irisSurfaceHover);
    await mouse.down(point);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(background(), scheme.irisSurfaceActive);
    await mouse.up();
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(background(), scheme.irisSurfaceHover);
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(background(), scheme.irisSurface.withAlpha(0));
    expect(background()!.a, 0);
    expect(scheme.irisSurface, const Color(0xFFFFFFFF));
    expect(scheme.irisSurfaceHover, const Color(0xFFF0F0F0));
    expect(scheme.irisSurfaceActive, const Color(0xFFE6E6E6));
  });
}
