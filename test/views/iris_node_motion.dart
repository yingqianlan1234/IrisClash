part of 'iris_nodes_test.dart';

void registerNodeMotion() {
  const phone = Size(390, 844);
  final hero = find.byKey(const ValueKey('primary-exit'));
  final panel = find.byType(IrisNodesExpandedPanel);
  final search = find.byKey(const ValueKey('node-search'));
  final field = find.byType(EditableText);
  const parent = '🖥️ 日常使用';

  testWidgets('only one page paints between deck, groups, search and swipe', (
    tester,
  ) async {
    await pumpNodes(tester, size: phone);
    Future<void> sample(Finder oldPage, Finder newPage) async {
      await tester.pump();
      for (final outgoing in [true, false]) {
        await tester.pump(const Duration(milliseconds: 50));
        final shown = outgoing ? oldPage : newPage;
        expect(shown, findsOneWidget);
        expect(outgoing ? newPage : oldPage, findsNothing);
        final fade = find
            .ancestor(of: shown, matching: find.byType(FadeTransition))
            .first;
        final opacity = tester.widget<FadeTransition>(fade).opacity.value;
        expect(opacity, inExclusiveRange(0.0, 1.0));
        if (outgoing) {
          await tester.pump(const Duration(milliseconds: 55));
          expect(oldPage, findsNothing);
          expect(newPage, findsOneWidget);
          expect(
            tester
                .widget<FadeTransition>(
                  find
                      .ancestor(
                        of: newPage,
                        matching: find.byType(FadeTransition),
                      )
                      .first,
                )
                .opacity
                .value,
            0,
          );
        }
      }
      await tester.pumpAndSettle();
    }

    final first = find.byKey(const ValueKey(('detail', parent, false)));
    final other = defaultGroups[1].name;
    final second = find.byKey(ValueKey(('detail', other, false)));
    final results = find.byKey(ValueKey(('detail', other, true)));
    await tester.tap(hero);
    await sample(hero, first);
    await tester.tap(find.byKey(ValueKey(other)));
    await sample(first, second);
    await tester.tap(search);
    await sample(second, results);
    await tester.tap(find.byKey(const ValueKey('group-back')));
    await sample(results, second);
    await tester.dragFrom(const Offset(24, 350), const Offset(255, 0));
    await sample(second, hero);
    await tester.tap(search);
    final global = find.byKey(const ValueKey('global-search'));
    await sample(hero, global);
    await tester.binding.handlePopRoute();
    await sample(global, hero);
  });

  testWidgets('outgoing text is inert and unmounted before the next fade', (
    tester,
  ) async {
    await pumpNodes(tester, size: phone);
    await tester.tap(hero);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(hero, findsOneWidget);
    expect(hero.hitTestable(), findsNothing);
    expect(panel, findsNothing);
    expect(TickerMode.valuesOf(tester.element(hero)).enabled, isFalse);
    expect(
      find.ancestor(
        of: hero,
        matching: find.byWidgetPredicate(
          (w) => w is ExcludeSemantics && w.excluding,
        ),
      ),
      findsWidgets,
    );
    for (final ms in [54, 1, 16, 40]) {
      await tester.pump(Duration(milliseconds: ms));
      expect(hero.evaluate().length + panel.evaluate().length, 1);
    }
    expect(panel, findsOneWidget);
    expect(hero, findsNothing);
    await tester.pumpAndSettle();
    await tester.tap(search);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 70));
    expect(field, findsNothing);
    await tester.pump(const Duration(milliseconds: 70));
    expect(field, findsOneWidget);
    expect(find.byKey(const ValueKey('exit-summary')), findsNothing);
    await tester.pumpAndSettle();
  });

  testWidgets('same-frame double tap creates just one group history entry', (
    tester,
  ) async {
    await pumpNodes(tester, size: phone);
    await tester.tap(hero);
    await tester.tap(hero);
    await tester.pumpAndSettle();
    expect(panel, findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(hero, findsOneWidget);
    expect(panel, findsNothing);
  });

  testWidgets('back during outgoing fade reverses to the interactive deck', (
    tester,
  ) async {
    await pumpNodes(tester, size: phone);
    await tester.tap(search);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 55));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(field, findsNothing);
    expect(hero.hitTestable(), findsOneWidget);
    expect(
      ModalRoute.of(tester.element(hero))!.willHandlePopInternally,
      isFalse,
    );
  });

  testWidgets('a cancelled swipe stays in detail and a full swipe returns', (
    tester,
  ) async {
    await pumpNodes(tester, size: phone);
    await tester.tap(hero);
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(const Offset(24, 350));
    await gesture.moveBy(const Offset(130, 0));
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(panel, findsOneWidget);
    await tester.dragFrom(const Offset(24, 350), const Offset(255, 0));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    expect(hero, findsOneWidget);
  });

  testWidgets('reduced motion changes pages on the first frame', (
    tester,
  ) async {
    await pumpNodes(tester, size: phone, reduced: true);
    await tester.tap(hero);
    await tester.pump();
    expect(hero, findsNothing);
    expect(panel.hitTestable(), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets(
    'global search bypasses timeout filter and selects the owning group',
    (tester) async {
      const target = '🇺🇸 洛杉矶 家宽';
      final (_, action, _) = await pumpNodes(
        tester,
        size: phone,
        hideTimeoutProxies: true,
        delayMap: const {
          defaultTestUrl: {target: -1, '🇸🇬 原生住宅': 72},
        },
      );
      final s = currentAppLocalizations;
      await tester.tap(find.text(s.nodePing));
      await tester.pumpAndSettle();
      expect(action.allTests.single, defaultGroups.map((g) => g.name));
      await tester.tap(search);
      await tester.pumpAndSettle();
      await tester.tap(find.text(s.timeout));
      await tester.pumpAndSettle();
      expect(find.text('原生住宅'), findsNothing);
      await tester.tap(find.text('洛杉矶 家宽'));
      await tester.pumpAndSettle();
      expect(action.proxyChanges, [('🏡 静态住宅IP', target)]);
      expect(
        tester.widget<IrisNodesExpandedPanel>(panel).group.name,
        '🏡 静态住宅IP',
      );
      expect(field, findsNothing);
    },
  );

  testWidgets('chain opens upstream without choosing a different outbound', (
    tester,
  ) async {
    final pre = defaultGroups.first.copyWith(name: '静态住宅IP前置');
    final (_, action, _) = await pumpNodes(
      tester,
      size: phone,
      groups: [defaultGroups[1], pre],
      delayMap: const {
        defaultTestUrl: {'🇸🇬 新加坡 aws 1Gbps': -1},
      },
    );
    expect(
      find.text(currentAppLocalizations.nodePolicyUpstream),
      findsOneWidget,
    );
    expect(find.text(currentAppLocalizations.nodePreTimeout), findsOneWidget);
    await tester.tap(hero);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining(currentAppLocalizations.nodeUpstream));
    await tester.pumpAndSettle();
    expect(tester.widget<IrisNodesExpandedPanel>(panel).group.name, pre.name);
    expect(
      find.text(currentAppLocalizations.nodePolicyUpstream),
      findsOneWidget,
    );
    expect(action.proxyChanges, isEmpty);
  });

  testWidgets(
    'selection transfers ink and locate returns to the long selected name',
    (tester) async {
      final name = List.filled(9, 'residential').join(' ');
      final group = defaultGroups.first.copyWith(
        type: GroupType.Selector,
        all: [
          const Proxy(name: '🇸🇬 新加坡 aws 1Gbps', type: 'AnyTLS'),
          Proxy(name: name, type: 'Vless', providerName: 'work'),
          for (var i = 0; i < 50; i++) Proxy(name: 'route $i', type: 'AnyTLS'),
        ],
      );
      await pumpNodes(tester, size: phone, groups: [group]);
      await tester.tap(hero);
      await tester.pumpAndSettle();
      final row = find.byKey(ValueKey('$parent.$name'));
      expect(tester.getSize(row).height, greaterThan(64));
      expect(tester.widget<Text>(find.text(name)).maxLines, isNull);
      expect(find.text('Vless · work'), findsOneWidget);
      await tester.tap(row);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(
        find.descendant(of: row, matching: find.byGlyph(AppGlyphs.check)),
        findsOneWidget,
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widgetList<NodeFrame>(find.byType(NodeFrame))
            .where((f) => f.active),
        hasLength(1),
      );
      await tester.dragFrom(const Offset(180, 650), const Offset(0, -1500));
      await tester.pumpAndSettle();
      expect(row.hitTestable(), findsNothing);
      await tester.tap(find.byKey(const ValueKey('node-locate')));
      await tester.pumpAndSettle();
      expect(row.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'live progress settles to a timeout and filters keep the current exit',
    (tester) async {
      const hk = '🇭🇰 香港 伪装住宅';
      const sg = '🇸🇬 新加坡 aws 1Gbps';
      final (container, action, _) = await pumpNodes(
        tester,
        size: phone,
        groups: [
          defaultGroups.first.copyWith(
            all: const [
              Proxy(name: hk, type: 'Vless'),
              Proxy(name: sg, type: 'AnyTLS'),
            ],
          ),
        ],
        delayMap: const {
          defaultTestUrl: {sg: 120},
        },
      );
      final s = currentAppLocalizations;
      expect(find.text(s.nodeClear), findsOneWidget);
      await tester.tap(hero);
      await tester.pumpAndSettle();
      final pending = container.read(pendingDelayTestsProvider.notifier);
      final key = delayTestKey(defaultTestUrl, hk);
      pending.start(key);
      await tester.pump();
      expect(find.text('···'), findsOneWidget);
      expect(find.textContaining('${s.nodeTesting} 1/2'), findsOneWidget);
      container.read(proxiesActionProvider.notifier).setDelays(const [
        Delay(name: hk, url: defaultTestUrl, value: -1),
      ]);
      pending.finish(key);
      await tester.pumpAndSettle();
      expect(find.text(s.timeout), findsOneWidget);
      expect(find.text('1/2 ${s.serviceAvailable}'), findsOneWidget);
      container.read(sortNumProvider.notifier).add();
      await tester.tap(find.text(s.nodeAvailable));
      await tester.pumpAndSettle();
      expect(find.text('香港 伪装住宅'), findsNothing);
      expect(find.text('新加坡 aws 1Gbps').hitTestable(), findsOneWidget);
      await tester.tap(find.text(s.nodeByDelay));
      await tester.pumpAndSettle();
      expect(
        container.read(proxiesStyleSettingProvider).sortType,
        ProxiesSortType.delay,
      );
      expect(action.proxyChanges, isEmpty);
    },
  );
}
