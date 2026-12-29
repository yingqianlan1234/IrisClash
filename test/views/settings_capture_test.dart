import 'package:fl_clash/common/app_localizations.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/tools.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/mitm_fakes.dart';

void main() {
  setUpAll(() => registerFallbackValue(<String, Object?>{}));

  testWidgets('decryption confirmation does not resume a saved capture', (
    tester,
  ) async {
    final harness = MitmViewHarness();
    final initial = defaultMitm.copyWith(enable: false, capture: true);
    await harness.pumpView(tester, mitm: initial, view: const ToolsView());
    harness.container.read(initProvider.notifier).value = true;
    await tester.pumpAndSettle();
    final l = currentAppLocalizations;
    final control = find.descendant(
      of: find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == l.httpCapture,
      ),
      matching: find.byType(IrisDetentSwitch),
    );
    for (final label in [l.cancel, l.confirm]) {
      await tester.tap(control);
      await tester.pumpAndSettle();
      expect(find.text(l.mitmEnableTip), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, label));
      await tester.pumpAndSettle();
      if (label == l.cancel) {
        expect(harness.saved(), initial);
        verifyNever(() => harness.mocks.api.generateMitmCertificate());
      }
    }
    verify(() => harness.mocks.api.generateMitmCertificate()).called(1);
    expect(harness.saved(), initial.copyWith(enable: true, capture: false));
    expect(tester.widget<IrisDetentSwitch>(control).value, isFalse);
    await tester.tap(control);
    await tester.pumpAndSettle();
    expect(harness.saved(), initial.copyWith(enable: true));
  });
}
