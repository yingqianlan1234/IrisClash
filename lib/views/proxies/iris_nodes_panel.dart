import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/ip_quality/ip_quality_sheet.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/ip_quality.dart';
import 'package:fl_clash/providers/outbound_ip.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/providers/routed_probe.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dashboard/widgets/current_outbound.dart' show isBuiltinOutbound;
import 'card.dart' show selectGroupProxy;
import 'iris_node_deck.dart';
import 'iris_node_frame.dart';
import 'iris_node_members.dart';
import 'iris_nodes_matrix.dart';

part 'iris_nodes_actions.dart';
part 'iris_nodes_relay.dart';

bool matchesGroupQuery(Proxy proxy, IrisLabelData? label, String rawQuery) {
  final needle = rawQuery.trim().toLowerCase();
  if (needle.isEmpty) return true;
  if (proxy.name.toLowerCase().contains(needle)) return true;
  if (nodeDescription(proxy).toLowerCase().contains(needle)) return true;
  if (label != null) {
    if (label.text.toLowerCase().contains(needle)) return true;
    for (final code in label.regions) {
      if (code.toLowerCase().contains(needle)) {
        return true;
      }
    }
  }
  return false;
}

class IrisNodesExpandedPanel extends ConsumerStatefulWidget {
  const IrisNodesExpandedPanel({
    super.key,
    required this.group,
    required this.header,
    required this.upstream,
    required this.targets,
    required this.onEnter,
    required this.visibleGroup,
    required this.labelCatalog,
    required this.searching,
    required this.toggleSearch,
    required this.query,
    required this.isPinned,
    required this.memberName,
    required this.effectiveNode,
    required this.onQueryChanged,
  });

  final Group group;
  final Group? upstream;
  final Widget Function(VoidCallback? locate, VoidCallback? test, bool testing)
  header;
  final Set<String> targets;
  final ValueChanged<String> onEnter;
  final Group visibleGroup;
  final IrisLabelCatalog labelCatalog;
  final bool searching;
  final VoidCallback toggleSearch;
  final String query;
  final bool isPinned;
  final String? memberName;
  final String effectiveNode;
  final ValueChanged<String> onQueryChanged;

  @override
  ConsumerState<IrisNodesExpandedPanel> createState() =>
      _IrisNodesExpandedPanelState();
}

class _IrisNodesExpandedPanelState
    extends ConsumerState<IrisNodesExpandedPanel> {
  final _scroll = _NodeScroll();
  int _pulse = 0;
  String? _located;
  final _lists = List.generate(3, (_) => ListController());
  bool _expanded = false;
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.query);
  }

  @override
  void didUpdateWidget(covariant IrisNodesExpandedPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.query != _searchController.text) {
      _searchController.value = TextEditingValue(
        text: widget.query,
        selection: TextSelection.collapsed(offset: widget.query.length),
      );
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    for (final list in _lists) {
      list.dispose();
    }
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _testTargets(List<Proxy> targets, bool matchedOnly) async {
    if (targets.isEmpty) return;
    final groupName = widget.group.name;
    final actions = ref.read(proxiesActionProvider.notifier);
    if (!matchedOnly) {
      await actions.delayTestPageGroup(groupName, matchSearch: false);
      return;
    }
    final testing = ref.read(delayTestingGroupsProvider.notifier);
    if (!testing.start(groupName)) return;
    try {
      await actions.delayTest(targets, widget.group.testUrl);
    } finally {
      testing.stop(groupName);
    }
  }

  void _restoreAuto() {
    ref
        .read(proxiesActionProvider.notifier)
        .changeProxyDebounce(widget.group.name, '');
  }

  List<Proxy> _resolveDisplayedProxies(
    Group group,
    Group visibleGroup,
    IrisLabelCatalog catalog,
    bool hasQuery,
  ) {
    if (!hasQuery) {
      return visibleGroup.all;
    }
    final rawMatched = [
      for (final proxy in group.all)
        if (matchesGroupQuery(
          proxy,
          catalog.nodeOf(proxy.name, groupName: group.name),
          widget.query,
        ))
          proxy,
    ];
    if (rawMatched.isEmpty) {
      return rawMatched;
    }
    final hideTimeout = ref.watch(
      proxiesStyleSettingProvider.select((state) => state.hideTimeoutProxies),
    );
    if (!hideTimeout) {
      return rawMatched;
    }
    final filtered = computeHideTimeout(
      groups: [group.copyWith(all: rawMatched)],
      allGroups: ref.watch(groupsProvider),
      delayMap: ref.watch(delaysAtLastTestBatchProvider),
      selectedMap: ref.watch(selectedMapProvider),
      defaultTestUrl: ref.watch(realTestUrlProvider()),
    );
    return filtered.first.all;
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.appLocalizations;
    final group = widget.group;
    final catalog = widget.labelCatalog;
    final hasQuery = widget.query.trim().isNotEmpty;
    final matched = _resolveDisplayedProxies(
      group,
      widget.visibleGroup,
      catalog,
      hasQuery,
    );
    final parts = classifyNodeMembers(
      matched,
      catalog.groups.keys.toSet(),
      isBuiltinOutbound,
    );
    final isTesting = ref.watch(
      delayTestingGroupsProvider.select((state) => state.contains(group.name)),
    );
    final member = widget.memberName;
    final sections = [
      (strings.nodeDirectMembers, parts.nodes, 0),
      (strings.relayGroups, parts.relays, 1),
      (strings.strategy, parts.policies, 2),
    ];
    final selected = sections.indexWhere(
      (section) => section.$2.any((p) => p.name == member),
    );
    final pre = widget.upstream;
    void locate() {
      final current = sections[selected];
      final list = _lists[current.$3];
      if (!list.isAttached) return;
      final reduced = context.disableAnimations;
      final index = current.$2.indexWhere((p) => p.name == member);
      _scroll.reveal(list, index, reduced).then((_) {
        if (!mounted || reduced || widget.memberName != member) return;
        setState(() {
          _located = member;
          _pulse++;
        });
      });
    }

    return Column(
      children: [
        widget.header(
          selected >= 0 ? locate : null,
          isTesting || group.all.isEmpty
              ? null
              : () => _testTargets(group.all, false),
          isTesting,
        ),
        if (widget.searching)
          _PanelActionRow(
            controller: _searchController,
            matchedCount: matched.length,
            isTesting: isTesting,
            onQueryChanged: widget.onQueryChanged,
            onTest: () => _testTargets(matched, true),
          ),
        Expanded(
          child: CustomScrollView(
            key: PageStorageKey((group.name, widget.searching)),
            controller: _scroll,
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!widget.searching) ...[
                      _meta(group),
                      ColoredBox(
                        color: NodeInk(context).line,
                        child: const SizedBox(height: 1.5),
                      ),
                      if (pre != null)
                        GroupSign(
                          group: pre,
                          isUpstream: true,
                          catalog: catalog,
                          onTap: () => widget.onEnter(pre.name),
                          prefix: strings.nodeUpstream,
                        ),
                      _exitDetails(),
                    ],
                    if (matched.isEmpty) _emptyMembers(hasQuery),
                  ],
                ),
              ),
              ..._memberSections(sections),
              SliverToBoxAdapter(
                child: SizedBox(height: irisScrollBottomClearance(context)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _exitDetails() {
    final strings = context.appLocalizations;
    final catalog = widget.labelCatalog;
    final group = widget.group;
    final node = widget.effectiveNode;
    final canVerifyExit = node.isNotEmpty && !isBuiltinOutbound(node);
    return IrisDisclosure(
      open: _expanded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            [
              strings.tailnetCurrentExit,
              catalog.nodeOf(node, groupName: group.name).text,
              if (canVerifyExit) strings.verifyExit,
            ].join(' · '),
            style: AppTextStyle.footnote.of(context),
          ),
          _RoleContextBar(
            key: ValueKey(node),
            effectiveNode: canVerifyExit ? node : null,
            onOpenConnections: () => ref
                .read(currentPageLabelProvider.notifier)
                .toPage(PageLabel.requests),
          ),
        ],
      ),
    );
  }

  Widget _meta(Group group) {
    final s = context.appLocalizations;
    final style = ref.watch(proxiesStyleSettingProvider);
    final notifier = ref.read(proxiesStyleSettingProvider.notifier);
    final byDelay = style.sortType == ProxiesSortType.delay;
    final hide = style.hideTimeoutProxies;
    final auto = group.type.isComputedSelected;
    final mode = auto
        ? (widget.isPinned ? s.pinnedGroup : s.auto)
        : s.manualGroup;
    final c = NodeInk(context);
    Widget toggle(String label, bool selected, VoidCallback tap) => Semantics(
      button: true,
      selected: selected,
      child: PressRegion(
        onTap: tap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
          decoration: nodeBox(
            selected ? NodeInk.black : const Color(0x00000000),
            selected ? NodeInk.black : const Color(0x00000000),
            width: 1,
            radius: 4,
          ),
          child: Text(
            label,
            style: nodeStyle(
              context,
              13,
              selected ? NodeInk.white : c.muted,
              FontWeight.w700,
            ),
          ),
        ),
      ),
    );
    return Container(
      margin: const EdgeInsets.only(top: 10, bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: nodeBox(c.well, c.line, width: 1, radius: 6),
      child: Wrap(
        spacing: 10,
        runSpacing: 6,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          PressRegion(
            key: const ValueKey('exit-summary'),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Wrap(
              spacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  mode,
                  style: nodeStyle(context, 13, c.ink, FontWeight.w700),
                ),
                Text('·', style: nodeStyle(context, 13, c.muted)),
                _Progress(group),
                GlyphIcon(
                  _expanded ? AppGlyphs.chevronDown : AppGlyphs.chevronForward,
                  size: 12,
                  color: c.muted,
                ),
              ],
            ),
          ),
          Container(
            decoration: nodeBox(
              c.dark ? c.paper : const Color(0xffe3e3dc),
              c.line,
              width: 1,
            ),
            padding: const EdgeInsets.all(2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 2,
                children: [
                  toggle(
                    s.nodeByDelay,
                    byDelay,
                    () => notifier.update(
                      (v) => v.copyWith(
                        sortType: byDelay
                            ? ProxiesSortType.none
                            : ProxiesSortType.delay,
                      ),
                    ),
                  ),
                  toggle(
                    s.nodeAvailable,
                    hide,
                    () => notifier.update(
                      (v) => v.copyWith(hideTimeoutProxies: !hide),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (auto && widget.isPinned)
            DecoratedBox(
              decoration: nodeBox(c.surface, c.ink, width: 1),
              child: _PanelButton(
                label: s.restoreAuto,
                glyph: AppGlyphs.refresh,
                onPressed: _restoreAuto,
              ),
            ),
        ],
      ),
    );
  }

  Widget _emptyMembers(bool hasQuery) {
    final scheme = context.colorScheme;
    final strings = context.appLocalizations;
    final group = widget.group;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        spacing: 10,
        children: [
          Text(
            hasQuery
                ? strings.noNodeMatch
                : group.all.isEmpty
                ? strings.proxyGroupEmpty
                : strings.allMembersHidden,
            style: AppTextStyle.subheadline
                .of(context)
                .copyWith(color: scheme.onSurfaceVariant),
          ),
          if (hasQuery)
            _PanelButton(
              label: strings.clearFilter,
              onPressed: widget.toggleSearch,
            )
          else if (group.all.isNotEmpty)
            _PanelButton(
              label: strings.showTimeouts,
              onPressed: () => ref
                  .read(proxiesStyleSettingProvider.notifier)
                  .update((s) => s.copyWith(hideTimeoutProxies: false)),
            ),
        ],
      ),
    );
  }

  List<Widget> _memberSections(List<(String, List<Proxy>, int)> sections) {
    final group = widget.group;
    final catalog = widget.labelCatalog;
    return [
      for (final section in sections)
        if (section.$2.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: _sectionHead(section.$1, section.$2.length, section.$3 == 1),
          ),
          if (section.$3 == 0)
            IrisNodesHairlineMatrix(
              group: group,
              proxies: section.$2,
              controller: _lists[0],
              selected: widget.memberName,
              pulse: _located == widget.memberName ? _pulse : 0,
              labelCatalog: catalog,
            )
          else
            SliverPrismList(
              key: ValueKey(section.$3),
              listController: _lists[section.$3],
              itemCount: section.$2.length,
              itemBuilder: (_, i) => Consumer(
                key: ValueKey(section.$2[i].name),
                builder: (context, ref, _) =>
                    _targetRow(context, ref, section.$2[i], section.$3 == 1),
              ),
            ),
        ],
    ];
  }

  Widget _sectionHead(String title, int count, bool relay) {
    final c = NodeInk(context);
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 7,
        children: [
          Wrap(
            spacing: 8,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text('$title  $count', style: nodeStyle(context, 14, c.ink)),
              if (relay)
                Text(
                  context.appLocalizations.nodeRelayHint,
                  style: nodeStyle(context, 13, c.muted, FontWeight.w600),
                ),
            ],
          ),
          if (relay)
            CustomPaint(
              size: const Size.fromHeight(1.5),
              painter: NodePattern(c.ink, dash: true),
            )
          else
            ColoredBox(color: c.ink, child: const SizedBox(height: 1.5)),
        ],
      ),
    );
  }

  Widget _targetRow(
    BuildContext context,
    WidgetRef ref,
    Proxy proxy,
    bool relay,
  ) {
    final s = context.appLocalizations;
    final name = proxy.name;
    final available = relay && widget.targets.contains(name);
    final exit = available
        ? ref.watch(realSelectedProxyStateProvider(name)).proxyName
        : null;
    final title = relay ? widget.labelCatalog.groupOf(name).text : name;
    final selected = widget.memberName == name;
    final computed = widget.group.type.isComputedSelected;
    final pinned =
        computed && ref.watch(proxyNameProvider(widget.group.name)) == name;
    void choose() => selectGroupProxy(
      ref,
      groupName: widget.group.name,
      groupType: widget.group.type,
      proxyName: name,
    );
    final delay = ref.watch(
      delayProvider(proxyName: name, testUrl: widget.group.testUrl),
    );
    final busy =
        ref.watch(
          delayTestPhaseProvider(
            proxyName: name,
            testUrl: widget.group.testUrl,
          ),
        ) !=
        null;
    final target = available
        ? ref.watch(groupsProvider.select((groups) => groups.getGroup(name)))
        : null;
    return NodeFrame(
      key: ValueKey('target-$name'),
      active: selected,
      relay: relay,
      pulse: selected && name == _located ? _pulse : 0,
      builder: (c) {
        if (!relay) {
          return PressRegion(
            onTap: choose,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(title, style: nodeStyle(context, 15.5, c.ink)),
                  ),
                  Text(s.select, style: nodeStyle(context, 13, c.muted)),
                ],
              ),
            ),
          );
        }
        final open = available ? () => widget.onEnter(name) : null;

        final primary = _relayPrimary(
          context,
          c,
          title,
          target,
          open,
          selected: selected,
        );
        final button = _relayButton(
          context,
          title,
          choose,
          selected: selected,
          pinned: pinned,
          computed: computed,
        );
        final latency = PressRegion(
          onTap: busy
              ? null
              : () => ref
                    .read(proxiesActionProvider.notifier)
                    .proxyDelayTest(proxy, widget.group.testUrl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44, maxWidth: 105),
            child: NodeDelay(colors: c, delay: delay, busy: busy),
          ),
        );

        return _relayLayout(
          c,
          primary: primary,
          button: button,
          latency: latency,
          open: open,
          selected: selected,
          title: title,
          source: widget.labelCatalog.groupOf(widget.group.name).text,
          finalName: exit == null || exit.isEmpty
              ? '—'
              : widget.labelCatalog.nodeOf(exit, groupName: name).text,
        );
      },
    );
  }
}

class _NodeScroll extends ScrollController {
  Duration? _duration;
  Future<void>? _motion;

  Future<void> reveal(ListController list, int index, bool reduced) {
    _duration = reduced ? null : IrisMotion.arrival;
    _motion = null;
    try {
      list.jumpToItem(index: index, scrollController: this, alignment: .5);
      return _motion ?? Future<void>.value();
    } finally {
      _duration = null;
    }
  }

  @override
  void jumpTo(double value) {
    final duration = _duration;
    if (duration == null) return super.jumpTo(value);
    _motion = animateTo(
      value.clamp(position.minScrollExtent, position.maxScrollExtent),
      duration: duration,
      curve: IrisMotion.shift,
    );
  }
}

class _Progress extends ConsumerWidget {
  const _Progress(this.group);
  final Group group;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.appLocalizations;
    final total = group.all.length;
    var available = 0;
    var pending = 0;
    final url = ref.watch(realTestUrlProvider(group.testUrl));
    final delays = ref.watch(delayDataSourceProvider);
    final tests = ref.watch(pendingDelayTestsProvider);
    final groups = ref.watch(groupsProvider);
    final map = ref.watch(selectedMapProvider);
    for (final p in group.all) {
      final state = groups.getGroup(p.name) == null
          ? null
          : computeRealSelectedProxyState(
              p.name,
              groups: groups,
              selectedMap: map,
            );
      final target = state?.proxyName ?? p.name;
      final effective = (state?.testUrl).takeFirstValid([url]);
      if ((delays[effective]?[target] ?? 0) > 0) available++;
      if (tests.isNotEmpty &&
          tests.containsKey(delayTestKey(effective, target))) {
        pending++;
      }
    }
    return Text(
      [
        if (pending > 0) '${s.nodeTesting} ${total - pending}/$total',
        '$available/$total ${s.serviceAvailable}',
      ].join(' · '),
      style: AppTextStyle.footnote
          .of(context)
          .toTabular
          .copyWith(color: NodeInk(context).muted),
    );
  }
}
