import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/dashboard/iris_glass.dart';
import 'package:fl_clash/views/dashboard/globe_calibration.dart';
import '../../helpers/test_app.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'iris_overview_test.dart';

class _Request extends SetupAction {
  final reply = Completer<bool>();
  final requests = <bool>[];
  @override
  Future<bool> setRunning(bool running, {bool initialize = false}) {
    requests.add(running);
    return reply.future;
  }
}

void main() {
  testWidgets('stopping locks taps and an error restores the action', (
    tester,
  ) async {
    final action = _Request();
    await pumpOverview(tester, action: action);
    final s = currentAppLocalizations;
    expect(
      find.bySemanticsLabel('${s.connected}, ${s.irisDisconnect}'),
      findsOneWidget,
    );
    final spot = tester.getCenter(find.text(s.irisDisconnect));
    await tester.tapAt(spot);
    await tester.pump();
    expect(find.text(s.irisStopping), findsOneWidget);
    await tester.tapAt(spot);
    expect(action.requests, [false]);
    action.reply.completeError(Exception('Service unavailable'));
    await tester.pumpAndSettle();
    expect(find.text(s.connected), findsOneWidget);
    expect(find.text(s.irisDisconnect), findsOneWidget);
  });
  testWidgets('connecting waits for completion and stopped readings are zero', (
    tester,
  ) async {
    final action = _Request();
    final (container, _) = await pumpOverview(
      tester,
      running: false,
      action: action,
    );
    final s = currentAppLocalizations;
    container
        .read(trafficsProvider.notifier)
        .addTraffic(const Traffic(up: 1048576));
    await tester.pump();
    expect(find.textContaining('0.00', findRichText: true), findsNWidgets(2));
    await tester.tap(find.text(s.irisConnect));
    await tester.pump();
    expect(find.text(s.irisStarting), findsOneWidget);
    container.read(runTimeProvider.notifier).value = 1000;
    await tester.pump();
    expect(find.text(s.irisStarting), findsOneWidget);
    action.reply.complete(true);
    await tester.pumpAndSettle();
    expect(find.text(s.connected), findsOneWidget);
  });
  testWidgets('power saver removes live glass filters', (tester) async {
    for (final light in [false, true]) {
      await tester.pumpWidget(
        TestApp(
          child: GlobeScope(
            layout: const IrisGlobeLayout(),
            change: null,
            light: light,
            child: BackdropGroup(
              child: Column(
                children: [
                  for (final depth in GlassDepth.values)
                    IrisGlass(
                      depth,
                      child: const SizedBox.square(dimension: 60),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      final filters = find.descendant(
        of: find.byType(IrisGlass),
        matching: find.byType(BackdropFilter),
      );
      expect(filters, findsNWidgets(light ? 0 : 5));
    }
  });
}
