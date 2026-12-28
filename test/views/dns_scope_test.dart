import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/form/form.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/providers/database.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'dns_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('unselected server drafts commit only on save', (tester) async {
    final container = await pumpDns(tester);
    final l = currentAppLocalizations;
    final before = container.read(patchClashConfigProvider);
    final profiles = container.read(profilesProvider);
    expect(find.text(l.customDnsNotice), findsOneWidget);

    Future<void> draft() async {
      await tester.tap(find.text('Nameserver'));
      await tester.pumpAndSettle();
      expect(find.byType(ListEditView), findsOneWidget);
      await tester.tap(find.byTooltip(l.add));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: find.byType(PopupMenu), matching: find.text(l.add)),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '192.0.2.53');
      await tester.tap(find.text(l.confirm));
      await tester.pumpAndSettle();
      expect(container.read(patchClashConfigProvider), before);
    }

    await draft();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.cancel));
    await tester.pumpAndSettle();
    expect(container.read(patchClashConfigProvider), before);

    await draft();
    container.read(currentProfileIdProvider.notifier).value = 2;
    await tester.pump();
    await tester.tap(find.byTooltip(l.save));
    await tester.pumpAndSettle();
    expect(find.text(l.customDnsNotice), findsNothing);
    final patch = container.read(patchClashConfigProvider);
    expect(patch.dnsOverrideKeys, {DnsOverrideKey.nameserver});
    expect(patch.dns.nameserver, [...defaultDns.nameserver, '192.0.2.53']);
    expect(container.read(profilesProvider), profiles);

    final toggle = find.descendant(
      of: find.widgetWithText(ConfigListEditItem, 'Nameserver'),
      matching: find.byType(Switch),
    );
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(container.read(patchClashConfigProvider).dnsOverrideKeys, isEmpty);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    final restored = container.read(patchClashConfigProvider);
    expect(restored.dnsOverrideKeys, {DnsOverrideKey.nameserver});
    expect(restored.dns.nameserver, defaultDns.nameserver);
    expect(container.read(profilesProvider), profiles);
  });

  testWidgets('advanced count and selection survive collapse', (tester) async {
    final container = await pumpDns(tester);
    final l = currentAppLocalizations;
    final before = container.read(patchClashConfigProvider);
    await tester.tap(find.text(l.advancedDns));
    await tester.pumpAndSettle();
    for (final title in [l.dnsListening, l.dnsResolution, l.dnsEnhanced]) {
      expect(find.text(title), findsOneWidget);
    }
    expect(container.read(patchClashConfigProvider), before);
    await tester.tap(find.text(l.respectRules));
    await tester.pumpAndSettle();
    final patch = container.read(patchClashConfigProvider);
    expect(patch.dnsOverrideKeys, {DnsOverrideKey.respectRules});
    await tester.tap(find.text(l.advancedDns));
    await tester.pumpAndSettle();
    expect(find.text(l.respectRules), findsNothing);
    expect(find.text('${l.overrideEntries} · 1'), findsOneWidget);
    expect(container.read(patchClashConfigProvider), patch);
  });
}
