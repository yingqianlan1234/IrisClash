import 'package:fl_clash/common/app_localizations.dart';
import 'package:fl_clash/common/system.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/form/rule_preset.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/profiles/resources.dart';
import 'package:fl_clash/views/hotkey.dart';
import 'package:fl_clash/views/navigation.dart';
import 'package:fl_clash/views/tools.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/glyph_finders.dart';
import '../helpers/host_scaffold.dart';
import '../helpers/mitm_fakes.dart';
import '../helpers/test_app.dart';

void main() {
  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [
        noMitmCertificate,
        navigationItemsStateProvider.overrideWithValue(
          NavigationItemsState(value: Navigation().getItems(openLogs: true)),
        ),
        viewModeProvider.overrideWithValue(ViewMode.mobile),
      ],
    );
    globalState.container = container;
    container.read(viewSizeProvider.notifier).value = const Size(420, 600);
  });

  tearDown(() => container.dispose());

  Future<void> pumpRows(WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TestApp(
          child: HostScaffold(
            body: Column(
              children: [
                ListItem(
                  leading: GlyphIcon(AppGlyphs.language),
                  title: Text('plain'),
                ),
                ListItem(
                  leading: GlyphIcon(AppGlyphs.logs, size: 24),
                  title: Text('sized'),
                ),
                ListItem(
                  leading: GlyphIcon(
                    AppGlyphs.wrench,
                    color: Color(0xFFFF0000),
                  ),
                  title: Text('colored'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('rows keep their line icons until the setting is on', (
    tester,
  ) async {
    void checkLine() {
      final box = tester.getRect(find.byGlyph(AppGlyphs.language));
      expect(box.size, const Size.square(22));
      const bare = 2.25 * 22 / 24;
      expect(box.left + bare, 20);
      expect(tester.getTopLeft(find.text('plain')).dx - (box.right - bare), 14);
    }

    void checkOverrides() {
      final sized = tester.getRect(find.byGlyph(AppGlyphs.logs));
      expect(sized.size, const Size.square(24));
      expect(
        tester.getTopLeft(find.text('sized')).dx - (sized.right - 2.25),
        16,
      );
      expect(
        tester.getSize(find.byGlyph(AppGlyphs.wrench)),
        const Size.square(24),
      );
    }

    await pumpRows(tester);
    checkLine();
    checkOverrides();
    expect(find.byType(GlyphBadge), findsNothing);

    container
        .read(themeSettingProvider.notifier)
        .update((state) => state.copyWith(filledPrefixIcons: true));
    await tester.pump();
    checkOverrides();
    expect(tester.getSize(find.byType(GlyphBadge)), const Size.square(30));
    expect(
      tester.getSize(find.byGlyph(AppGlyphs.language)),
      const Size.square(20),
    );
    expect(
      tester.getTopLeft(find.text('plain')).dx -
          tester.getTopRight(find.byType(GlyphBadge)).dx,
      12,
    );

    container
        .read(themeSettingProvider.notifier)
        .update((state) => state.copyWith(filledPrefixIcons: false));
    await tester.pump();
    expect(find.byType(GlyphBadge), findsNothing);
    checkLine();
    checkOverrides();
  });

  for (final grouped in [false, true]) {
    testWidgets('prefix changes keep state and focus (grouped: $grouped)', (
      tester,
    ) async {
      Future<void> showRow({bool icon = true, bool filled = false}) async {
        final item = ListItem(
          leading: icon ? const GlyphIcon(AppGlyphs.logs) : null,
          title: const Focus(key: Key('title'), child: Text('title')),
          trailing: const Focus(key: Key('tail'), child: Text('tail')),
        );
        await tester.pumpWidget(
          TestApp(
            child: HostScaffold(
              body: ListLeadingStyle(
                toneOf: filled ? glyphToneOf : null,
                child: grouped ? generateGroup([item]) : item,
              ),
            ),
          ),
        );
        await tester.pump();
      }

      await showRow(icon: false);
      for (final slot in ['title', 'tail']) {
        final focus = Focus.of(tester.element(find.text(slot)));
        final state = tester.state(find.byKey(Key(slot)));
        focus.requestFocus();
        await tester.pump();
        expect(focus.hasPrimaryFocus, isTrue);
        for (final (icon, filled) in [
          (true, false),
          (true, true),
          (false, false),
        ]) {
          await showRow(icon: icon, filled: filled);
          expect(tester.state(find.byKey(Key(slot))), same(state));
          expect(focus.hasPrimaryFocus, isTrue);
        }
      }
    });
  }

  for (final theme in [const _ResolvingIconTheme(), _ScopedIconTheme()]) {
    testWidgets(
      'the row resolves ${theme.runtimeType} for the glyph and its fit',
      (tester) async {
        await tester.pumpWidget(
          TestApp(
            child: HostScaffold(
              body: IconTheme(
                data: theme,
                child: const ListItem(
                  leading: GlyphIcon(AppGlyphs.backupRestore),
                  title: Text('backup'),
                ),
              ),
            ),
          ),
        );
        final icon = find.byGlyph(AppGlyphs.backupRestore);
        final box = tester.getRect(icon);
        final paint = tester.widget<CustomPaint>(
          find.descendant(of: icon, matching: find.byType(CustomPaint)),
        );
        expect(box.size, const Size.square(28));
        expect(
          tester.getTopLeft(find.text('backup')).dx -
              box.right +
              2.25 * 28 / 24,
          16,
        );
        expect((paint.painter! as GlyphPainter).fill, 1);
      },
    );
  }

  for (final fill in [0.0, 1.0]) {
    testWidgets('custom glyph keeps its drawing and fit at fill $fill', (
      tester,
    ) async {
      const icon = _CustomGlyph();
      const item = ListItem(leading: icon, title: Text('custom'));
      for (final row in [
        item,
        generateGroup(const [item]),
      ]) {
        await tester.pumpWidget(
          TestApp(
            child: HostScaffold(
              body: IconTheme(
                data: IconThemeData(size: 28, fill: fill),
                child: row,
              ),
            ),
          ),
        );
        final box = tester.getRect(find.byWidget(icon));
        expect(box.size, const Size.square(34));
        expect(tester.getTopLeft(find.text('custom')).dx - box.right + 3, 16);
      }
    });
  }

  testWidgets('an inherited fill keeps the original glyph geometry', (
    tester,
  ) async {
    for (final fill in [1.0, 0.5, 0.0]) {
      await tester.pumpWidget(
        TestApp(
          child: HostScaffold(
            body: IconTheme.merge(
              data: IconThemeData(size: 28, fill: fill),
              child: const ListItem(
                leading: GlyphIcon(AppGlyphs.backupRestore),
                title: Text('backup'),
              ),
            ),
          ),
        ),
      );
      final icon = find.byGlyph(AppGlyphs.backupRestore);
      final paint = tester.widget<CustomPaint>(
        find.descendant(of: icon, matching: find.byType(CustomPaint)),
      );
      final box = tester.getRect(icon);
      expect(box.size, Size.square(fill == 0 ? 22 : 28));
      expect(
        tester.getTopLeft(find.text('backup')).dx -
            box.right +
            box.width * 2.25 / 24,
        fill == 0 ? 14 : 16,
      );
      expect((paint.painter! as GlyphPainter).fill, fill);
    }
  });

  testWidgets(
    'grouped rows use the card size for inherited fill until badged',
    (tester) async {
      for (final badged in [false, true]) {
        await tester.pumpWidget(
          TestApp(
            child: HostScaffold(
              body: IconTheme.merge(
                data: const IconThemeData(size: 28, fill: 1),
                child: ListLeadingStyle(
                  toneOf: badged ? glyphToneOf : null,
                  child: generateGroup(const [
                    ListItem(
                      leading: GlyphIcon(AppGlyphs.logs),
                      title: Text('logs'),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        );
        final icon = find.byGlyph(AppGlyphs.logs);
        expect(tester.getSize(icon), const Size.square(20));
        final box = tester.getRect(badged ? find.byType(GlyphBadge) : icon);
        final gap = tester.getTopLeft(find.text('logs')).dx - box.right;
        expect(badged ? gap : gap + 2.25 * 20 / 24, badged ? 12 : 16);
      }
    },
  );

  testWidgets('inherited card and fallback themes keep item metrics', (
    tester,
  ) async {
    await tester.pumpWidget(
      const TestApp(
        child: HostScaffold(
          body: Card(
            child: Column(
              children: [
                ListItem(
                  leading: GlyphIcon(AppGlyphs.logs),
                  title: Text('card'),
                ),
                IconTheme(
                  data: IconThemeData.fallback(),
                  child: ListItem(
                    leading: GlyphIcon(AppGlyphs.language),
                    title: Text('fallback'),
                  ),
                ),
                ListItem(
                  leading: GlyphIcon(AppGlyphs.wrench, size: 32),
                  title: Text('custom'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    for (final (glyph, title, size, gap) in [
      (AppGlyphs.logs, 'card', 22.0, 14),
      (AppGlyphs.language, 'fallback', 22.0, 14),
      (AppGlyphs.wrench, 'custom', 32.0, 16),
    ]) {
      final box = tester.getRect(find.byGlyph(glyph));
      expect(box.size, Size.square(size));
      expect(
        tester.getTopLeft(find.text(title)).dx - box.right + 2.25 * size / 24,
        gap,
      );
    }
  });

  Future<void> openTask(WidgetTester tester, String title) async {
    final task = find.text(title);
    await tester.ensureVisible(task);
    await tester.pumpAndSettle();
    await tester.tap(task);
    await tester.pumpAndSettle();
  }

  Future<void> closeTask(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  testWidgets('Tools aligns icon slots, labels and dividers across widths', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    for (final width in [390.0, 402.0, 420.0]) {
      final size = Size(width, 2000);
      tester.view.physicalSize = size;
      container.read(viewSizeProvider.notifier).value = size;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TestApp(child: ToolsView()),
        ),
      );
      await tester.pumpAndSettle();
      final l = currentAppLocalizations;
      for (final (glyph, title) in [
        (AppGlyphs.backupRestore, 'Backup and restore'),
        (AppGlyphs.dns, l.globalDnsTitle),
      ]) {
        expect(find.text(title).hitTestable(), findsOneWidget);
        final icon = find.byGlyph(glyph);
        final row = find.ancestor(of: icon, matching: find.byType(IrisListRow));
        final well = find.ancestor(
          of: icon,
          matching: find.byType(IrisIconWell),
        );
        final slot = tester.getRect(well);
        expect(slot.size, const Size.square(28));
        expect(slot.left - tester.getTopLeft(row).dx, 16);
        expect(tester.getSize(icon), const Size.square(17));
        expect(tester.getCenter(icon), slot.center);
        expect(tester.getTopLeft(find.text(title)).dx - slot.right, 12);
      }
      expectIrisDivider(tester, find.text(l.globalDnsTitle));
    }
  });

  test('a glyph keeps its functional group across pages', () {
    expect(glyphToneOf(AppGlyphs.language), GlyphTone.settings);
    expect(glyphToneOf(AppGlyphs.wrench), GlyphTone.connection);
    expect(glyphToneOf(AppGlyphs.backupRestore), GlyphTone.data);
    expect(glyphToneOf(AppGlyphs.gavel), GlyphTone.system);
  });

  Future<void> show(WidgetTester tester, Widget page) async {
    const size = Size(420, 3200);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    container.read(viewSizeProvider.notifier).value = size;
    container
        .read(themeSettingProvider.notifier)
        .update((s) => s.copyWith(filledPrefixIcons: true));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(child: page),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byType(page is ToolsView ? IrisIconWell : GlyphBadge),
      findsWidgets,
    );
  }

  testWidgets('tool sections keep semantic tones with optional rows hidden', (
    tester,
  ) async {
    container
        .read(appSettingProvider.notifier)
        .update((s) => s.copyWith(developerMode: true));
    await show(tester, const ToolsView());
    final l = currentAppLocalizations;
    void checkBadges(Map<Glyph, GlyphTone> expected) {
      final badges = tester.widgetList<GlyphBadge>(find.byType(GlyphBadge));
      for (final MapEntry(key: glyph, value: tone) in expected.entries) {
        expect(badges.singleWhere((badge) => badge.glyph == glyph).tone, tone);
      }
    }

    void checkTones(Map<Glyph, GlyphTone> expected) {
      checkBadges(expected);
      expect(expected.values.toSet().length, greaterThanOrEqualTo(2));
    }

    void checkWells(Map<Glyph, IrisIconTone> expected) {
      final wells = tester.widgetList<IrisIconWell>(find.byType(IrisIconWell));
      for (final MapEntry(key: glyph, value: tone) in expected.entries) {
        expect(wells.singleWhere((well) => well.glyph == glyph).tone, tone);
      }
    }

    const mainWells = {
      AppGlyphs.sun: IrisIconTone.neutral,
      AppGlyphs.key: IrisIconTone.neutral,
      AppGlyphs.dns: IrisIconTone.neutral,
      AppGlyphs.backupRestore: IrisIconTone.neutral,
      AppGlyphs.eye: IrisIconTone.secondary,
      AppGlyphs.profiles: IrisIconTone.neutral,
      AppGlyphs.resources: IrisIconTone.neutral,
      AppGlyphs.sparkle: IrisIconTone.accent,
    };
    expect(mainWells.values.toSet().length, 3);
    checkWells(mainWells);
    expectIrisSection(tester, AppGlyphs.dns, [
      AppGlyphs.dns,
      if (system.isAndroid) AppGlyphs.appsList,
      AppGlyphs.key,
    ]);
    expectIrisSection(tester, AppGlyphs.backupRestore, [
      AppGlyphs.paintbrush,
      AppGlyphs.backupRestore,
      AppGlyphs.info,
    ]);
    await openTask(tester, l.morePreferences);
    expectIrisSection(tester, AppGlyphs.clock, [
      AppGlyphs.sliders,
      AppGlyphs.clock,
      AppGlyphs.gavel,
      AppGlyphs.cpu,
    ]);
    checkWells({
      ...mainWells,
      AppGlyphs.clock: IrisIconTone.neutral,
      AppGlyphs.gavel: IrisIconTone.neutral,
      AppGlyphs.cpu: IrisIconTone.neutral,
    });
    container
        .read(appSettingProvider.notifier)
        .update((s) => s.copyWith(developerMode: false));
    await tester.pumpAndSettle();
    checkWells({
      ...mainWells,
      AppGlyphs.clock: IrisIconTone.neutral,
      AppGlyphs.gavel: IrisIconTone.neutral,
    });
    expectIrisSection(tester, AppGlyphs.clock, [
      AppGlyphs.sliders,
      AppGlyphs.clock,
      AppGlyphs.gavel,
    ]);
    expect(find.byGlyph(AppGlyphs.cpu), findsNothing);
    await openTask(tester, l.appearanceLanguage);
    checkBadges({
      AppGlyphs.language: GlyphTone.settings,
      if (system.isDesktop) AppGlyphs.keyboard: GlyphTone.settings,
    });
    expect(
      find.byGlyph(AppGlyphs.keyboard),
      system.isDesktop ? findsOneWidget : findsNothing,
    );
    expect(find.byGlyph(AppGlyphs.cpu), findsNothing);
    await closeTask(tester);
    await openTask(tester, l.networkAndCore);
    checkTones({
      AppGlyphs.wifi: GlyphTone.connection,
      AppGlyphs.devices: GlyphTone.system,
    });
    await closeTask(tester);
    await tester.tap(find.byGlyph(AppGlyphs.search).first);
    await tester.pumpAndSettle();
    for (final (label, glyph, tone) in [
      (l.general, AppGlyphs.settings, GlyphTone.settings),
      (l.httpCapture, AppGlyphs.eye, GlyphTone.settings),
      (l.logs, AppGlyphs.logs, GlyphTone.system),
      (l.serviceStatus, AppGlyphs.signal, GlyphTone.connection),
      (l.memoryInfo, AppGlyphs.memory, GlyphTone.connection),
      (l.dnsQueries, AppGlyphs.connections, GlyphTone.connection),
    ]) {
      await tester.enterText(find.byType(EditableText), label);
      await tester.pumpAndSettle();
      expect(
        find
            .widgetWithText(
              IrisListRow,
              '${label == l.logs
                  ? l.diagnosticsTitle
                  : label == l.general
                  ? l.coreAndGeneral
                  : label} · ${l.searchGlobal}',
            )
            .hitTestable(),
        findsOneWidget,
      );
      checkWells({glyph: IrisIconTone.neutral});
      expect(glyphToneOf(glyph), tone);
      if (label != l.logs) {
        expect(find.byGlyph(AppGlyphs.logs), findsNothing);
      }
    }
    expect(glyphToneOf(AppGlyphs.appsList), GlyphTone.connection);
  });

  testWidgets('long settings sections vary their glyph tones', (tester) async {
    await show(tester, const ResourceEditors());
    expectVariedGlyphSections([4]);
    await show(tester, const HotKeyView());
    expectVariedGlyphSections([3, 4, 3]);
    await show(tester, RulePresetSheet(onAdd: (_) {}));
    expectVariedGlyphSections([7]);
  });
}

class _ResolvingIconTheme extends IconThemeData {
  const _ResolvingIconTheme() : super(size: 28, fill: 1);

  @override
  IconThemeData resolve(BuildContext context) => copyWith(fill: 0);
}

class _ScopedIconTheme extends IconThemeData {
  @override
  IconThemeData merge(IconThemeData? other) => _ScopedIconTheme();

  @override
  IconThemeData resolve(BuildContext context) =>
      identical(
        context.dependOnInheritedWidgetOfExactType<IconTheme>()?.data,
        this,
      )
      ? copyWith(size: 28, fill: 1)
      : copyWith(size: 20, fill: 0.5);
}

class _CustomGlyph extends GlyphIcon {
  const _CustomGlyph() : super(AppGlyphs.backupRestore);

  @override
  ListLeadingFit leadingFitIn(BuildContext context) =>
      const ListLeadingFit.ink(3);

  @override
  Widget build(BuildContext context) => const SizedBox.square(dimension: 34);
}
