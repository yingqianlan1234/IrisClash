import 'dart:convert';

import 'package:fl_clash/common/app_localizations.dart';
import 'package:fl_clash/common/preferences.dart';
import 'package:fl_clash/features/connection/ai/gateway.dart';
import 'package:fl_clash/features/connection/ai/prompt.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/connection/assistant.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/preferences.dart';
import '../helpers/test_app.dart';
import '../helpers/test_profiles.dart';

class _Gateway extends AssistantGateway {
  bool invalid = false;
  final sent = <List<Message>>[];

  @override
  Future<({int used, int limit})> quota(String pass) async {
    if (invalid) throw AssistantError.invalid;
    return (used: 0, limit: 3);
  }

  @override
  Future<String> chat(String pass, List<Message> messages) async {
    sent.add(messages);
    throw AssistantError.network;
  }
}

void main() {
  late ProviderContainer container;
  late _Gateway gateway;

  setUp(() async {
    await mockPreferences({'assistantPass': 'test-pass'});
    gateway = _Gateway();
    container = ProviderContainer(
      overrides: [
        currentProfileIdProvider.overrideWithBuild((_, _) => 1),
        profilesProvider.overrideWith(
          () => TestProfiles(const [
            Profile(id: 1, autoUpdateDuration: Duration.zero),
            Profile(id: 2, autoUpdateDuration: Duration.zero),
          ]),
        ),
      ],
    );
    addTearDown(container.dispose);
    globalState.container = container;
    container.listen(currentProfileProvider, (_, _) {});
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          child: ConnectionAssistant(createGateway: () => gateway),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('invalid credentials return to activation', (tester) async {
    gateway.invalid = true;
    await open(tester);
    final l = currentAppLocalizations;
    expect(find.text(l.aiInvalid), findsOneWidget);
    expect(find.text(l.aiActivate), findsOneWidget);
    expect(await preferences.assistantPass(), isNull);
    expect(gateway.sent, isEmpty);
  });

  for (final switchProfile in [false, true]) {
    testWidgets(
      'settings preview and send with profile switch $switchProfile',
      (tester) async {
        await open(tester);
        final l = currentAppLocalizations;
        expect(find.text(l.aiSettingsScope), findsOneWidget);
        expect(find.text(l.aiList), findsNothing);
        await tester.enterText(find.byType(EditableText), 'Explain routing');
        await tester.tap(find.text(l.aiPreview));
        await tester.pumpAndSettle();
        expect(find.text(l.aiRecipient), findsOneWidget);
        expect(find.text('${l.aiCount} · 0'), findsOneWidget);
        expect(gateway.sent, isEmpty);
        final details = find.text(l.aiDetails);
        await tester.ensureVisible(details);
        await tester.tap(details);
        await tester.pumpAndSettle();
        expect(find.text(assistantPrompt), findsOneWidget);
        await tester.ensureVisible(details);
        await tester.tap(details);
        await tester.pumpAndSettle();
        expect(find.text(assistantPrompt), findsNothing);
        expect(gateway.sent, isEmpty);
        if (switchProfile) {
          container.read(currentProfileIdProvider.notifier).value = 2;
          expect(container.read(currentProfileProvider)?.id, 2);
        }
        await tester.ensureVisible(find.text(l.aiSend));
        await tester.pumpAndSettle();
        await tester.tap(find.text(l.aiSend));
        await tester.pumpAndSettle();
        if (switchProfile) {
          expect(gateway.sent, isEmpty);
          expect(find.text(l.aiStale), findsOneWidget);
        } else {
          final payload = jsonDecode(gateway.sent.single.last['content']!);
          expect(payload['snapshot']['connections'], isEmpty);
          expect(find.text(l.aiNetwork), findsOneWidget);
        }
        expect(find.text(l.aiPreview), findsOneWidget);
        expect(find.text(l.aiWait), findsNothing);
        expect(find.text(l.aiSend), findsNothing);
      },
    );
  }
}
