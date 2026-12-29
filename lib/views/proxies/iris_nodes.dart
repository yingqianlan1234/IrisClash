import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dashboard/iris_overview.dart' show resolveOverviewPrimaryGroup;
import 'iris_node_deck.dart';
import 'iris_node_frame.dart';
import 'iris_node_transition.dart';
import 'iris_node_search.dart';
import 'iris_nodes_panel.dart';

class IrisNodesView extends ConsumerStatefulWidget {
  const IrisNodesView({
    super.key,
    required this.isLoading,
    required this.isUnlisted,
  });

  final bool isLoading;
  final bool isUnlisted;

  @override
  ConsumerState<IrisNodesView> createState() => _IrisNodesViewState();
}

class _IrisNodesViewState extends ConsumerState<IrisNodesView> {
  final _labels = Expando<IrisLabelCatalog>();
  final _path = <String>[];
  final _queries = <String, String>{};
  PageStorageBucket _bucket = PageStorageBucket();
  bool _global = false;
  bool _testingAll = false;
  double _drag = 0;
  final _history = <LocalHistoryEntry>[];
  ModalRoute<dynamic>? _route;
  bool _active = true;
  bool _wide = false;
  String? _current;
  String? _search;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (_route != route) _trim(0);
    _route = route;
    _active = PageActivityScope.isActiveOf(context);
  }

  void _trim(int depth) {
    while (_history.length > depth) {
      _history.removeLast().remove();
    }
  }

  void _syncHistory() {
    if (!mounted) return;
    final route = _route;
    final depth = !_active || route == null || _current == null && !_global
        ? 0
        : (_wide ? (_path.length - 1).clamp(0, _path.length) : _path.length) +
              (_search == null ? 0 : 1) +
              (_global ? 1 : 0);
    _trim(depth);
    while (_history.length < depth) {
      final expected = _history.length + 1;
      late final LocalHistoryEntry entry;
      entry = LocalHistoryEntry(
        impliesAppBarDismissal: false,
        onRemove: () {
          if (_history.lastOrNull != entry || _history.length != expected) {
            return;
          }
          _history.removeLast();
          if (mounted && _active && (_current != null || _global)) _back();
        },
      );
      _history.add(entry);
      route!.addLocalHistoryEntry(entry);
    }
  }

  @override
  void dispose() {
    _trim(0);
    super.dispose();
  }

  void _reset() {
    _global = false;
    _current = _search = null;
    _trim(0);
    _path.clear();
    _queries.clear();
    _bucket = PageStorageBucket();
  }

  void _browse(String name, {bool replace = false}) {
    setState(() {
      _global = false;
      if (replace) _path.clear();
      final index = _path.indexOf(name);
      if (index < 0) {
        _path.add(name);
      } else {
        _path.removeRange(index + 1, _path.length);
      }
      _current = name;
      _search = (_queries[name] ?? '').isEmpty ? null : name;
    });
    _syncHistory();
  }

  void _toggleSearch() {
    setState(() {
      if (_search != null) _queries.remove(_search);
      _search = _search == null ? _current : null;
    });
    _syncHistory();
  }

  void _back() {
    if (_global) {
      setState(() => _global = false);
      _syncHistory();
      return;
    }
    if (_search != null) return _toggleSearch();
    if (_path.length <= (_wide ? 1 : 0)) return;
    setState(() {
      _path.removeLast();
      _current = _path.lastOrNull;
      _search = (_queries[_current] ?? '').isEmpty ? null : _current;
    });
    _syncHistory();
  }

  @override
  Widget build(BuildContext context) {
    final profileId = ref.read(currentProfileIdProvider);
    ref.listen(currentProfileIdProvider, (_, _) => setState(_reset));
    ref.listen(currentPageLabelProvider, (_, page) {
      if (page != PageLabel.proxies) setState(_reset);
    });
    final strings = context.appLocalizations;
    final groups = ref.watch(currentGroupsStateProvider.select((s) => s.value));
    final visible = ref.watch(
      visibleGroupsStateProvider.select((s) => s.value),
    );
    final mode = ref.watch(patchClashConfigProvider.select((s) => s.mode));
    final byName = {for (final g in groups) g.name: g};
    ref.listen(unfoldSetProvider, (_, names) {
      if (ref.read(currentProfileIdProvider) != profileId) return;
      if (!_active && ref.read(currentPageLabelProvider) != PageLabel.proxies) {
        return;
      }
      final name = names.where(byName.containsKey).firstOrNull;
      if (name != null) _browse(name, replace: true);
    });
    if (widget.isLoading || widget.isUnlisted || groups.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncHistory());
      _global = false;
      _current = _search = null;
    }
    if (widget.isLoading) {
      return const Center(child: ActivityIndicator(size: 28));
    }
    if (widget.isUnlisted) return const SizedBox.shrink();
    final stale = _path.indexWhere((name) => !byName.containsKey(name));
    if (stale >= 0) {
      _path.removeRange(stale, _path.length);
      _queries.removeWhere((name, _) => !byName.containsKey(name));
    }
    if (groups.isEmpty) {
      return Center(
        child: mode == Mode.direct
            ? PressRegion(
                onTap: () => ref
                    .read(setupActionProvider.notifier)
                    .changeMode(Mode.rule),
                child: Text(
                  '${strings.actionDirectMode}  →  ${Mode.rule.label}',
                ),
              )
            : Text(strings.nullTip(strings.proxies)),
      );
    }
    final all = ref.watch(groupsProvider);
    final source = all.isEmpty ? groups : all;
    final index = {for (final g in source) g.name};
    final catalog = _labels[source] ??= resolveIrisLabelCatalog(
      groupNames: index.toList(),
      nodesByGroup: {
        for (final g in source) g.name: [for (final p in g.all) p.name],
      },
    );
    final match = mode == Mode.rule && profileId != null
        ? ref.watch(profileMatchTargetProvider(profileId)).asData?.value
        : null;
    final primary =
        resolveOverviewPrimaryGroup(mode, groups, matchTarget: match) ??
        groups.first;
    return IrisHeaderOverlay(
      child: ColoredBox(
        color: NodeInk(context).paper,
        child: PageStorage(
          bucket: _bucket,
          child: LayoutBuilder(
            builder: (context, box) =>
                _layout(context, box, groups, visible, catalog, primary),
          ),
        ),
      ),
    );
  }

  Widget _layout(
    BuildContext context,
    BoxConstraints box,
    List<Group> groups,
    List<Group> visible,
    IrisLabelCatalog catalog,
    Group primary,
  ) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncHistory());
    _wide = box.maxWidth >= 840;
    final current = _path.lastOrNull ?? (_wide ? groups.first.name : null);
    _current = current;
    if (_search != current) {
      _search = (_queries[current] ?? '').isEmpty ? null : current;
    }
    final active = groups.indexWhere((g) => g.name == current);
    final back = _path.length > (_wide ? 1 : 0) || _global || _search != null;
    void switchTo(String name) {
      if (_global) _queries.remove(name);
      _browse(name, replace: true);
    }

    final deck = _deck(groups, catalog, primary, switchTo);
    final detail = current == null
        ? null
        : _panel(groups[active], catalog, visible, groups, back, switchTo);
    final content = _global
        ? NodeSearch(
            key: const ValueKey('global-search'),
            groups: groups,
            catalog: catalog,
            onBack: _back,
            onOpen: switchTo,
          )
        : _wide
        ? Row(
            key: const ValueKey('wide'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: box.maxWidth >= 1200 ? 336 : 312, child: deck),
              SizedBox(
                width: 20,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Container(
                      width: 1,
                      color: context.colorScheme.irisLineHairline,
                    ),
                  ),
                ),
              ),
              Expanded(child: NodeTransition(child: detail!)),
            ],
          )
        : detail ?? deck;
    final mobile = box.maxWidth <= 600;
    final x = mobile
        ? 16.0
        : _wide
        ? 24.0
        : 20.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        x,
        MediaQuery.paddingOf(context).top + (mobile ? 56 : 12),
        x,
        0,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: _wide ? 1280 : 760),
          child: CallbackShortcuts(
            bindings: {
              if (back) const SingleActivator(LogicalKeyboardKey.escape): _back,
            },
            child: Focus(
              autofocus: true,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragStart: back ? (_) => _drag = 0 : null,
                onHorizontalDragUpdate: back
                    ? (d) => _drag += d.delta.dx
                    : null,
                onHorizontalDragEnd: back
                    ? (d) {
                        if (_drag > box.maxWidth * .24 ||
                            _drag > 24 && (d.primaryVelocity ?? 0) > 520) {
                          _back();
                        }
                        _drag = 0;
                      }
                    : null,
                onHorizontalDragCancel: back ? () => _drag = 0 : null,
                child: NodeTransition(key: ValueKey(_wide), child: content),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _testAll(List<Group> groups) async {
    if (_testingAll) return;
    setState(() => _testingAll = true);
    try {
      await ref.read(proxiesActionProvider.notifier).delayTestGroups(groups);
    } finally {
      if (mounted) setState(() => _testingAll = false);
    }
  }

  Widget _deck(
    List<Group> groups,
    IrisLabelCatalog catalog,
    Group primary,
    ValueChanged<String> open,
  ) {
    final c = NodeInk(context);
    final s = context.appLocalizations;
    return Column(
      key: const ValueKey('deck'),
      children: [
        Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Text(s.nodes, style: IrisTypography.h1(context)),
              ),
            ),
            _icon(
              _wide ? 'global-search-button' : 'node-search',
              s.search,
              Glyphs.search,
              () {
                if (_global) return;
                setState(() => _global = true);
                _syncHistory();
              },
            ),
            _testButton(_testingAll, () => _testAll(groups)),
          ],
        ),
        Expanded(
          child: CustomScrollView(
            key: const PageStorageKey(('deck',)),
            slivers: [
              SliverToBoxAdapter(
                child: GroupSign(
                  key: const ValueKey('primary-exit'),
                  group: primary,
                  upstream: upstreamGroup(primary, groups, catalog),
                  hero: true,
                  catalog: catalog,
                  onTap: () => open(primary.name),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CustomPaint(
                        size: const Size.fromHeight(3),
                        painter: DotRule(c.muted),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        s.proxyGroup,
                        style: AppTextStyle.caption1
                            .of(context)
                            .copyWith(color: c.muted),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPrismList(
                itemCount: groups.length,
                // Measured sign height at the reference text size.
                estimatedItemExtent: MediaQuery.textScalerOf(
                  context,
                ).scale(94.7),
                itemBuilder: (_, i) => DecoratedBox(
                  decoration: BoxDecoration(
                    border: i == 0
                        ? null
                        : Border(top: BorderSide(width: 0, color: c.line)),
                  ),
                  child: GroupSign(
                    key: ValueKey('node-group-${groups[i].name}'),
                    group: groups[i],
                    isUpstream: isUpstreamGroup(groups[i], groups, catalog),
                    catalog: catalog,
                    upstream: upstreamGroup(groups[i], groups, catalog),
                    active: groups[i].name == _current,
                    onTap: () => open(groups[i].name),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(height: irisScrollBottomClearance(context)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _icon(String key, String label, Glyph glyph, VoidCallback? tap) =>
      Tooltip(
        message: label,
        child: PressRegion(
          key: ValueKey(key),
          onTap: tap,
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: GlyphIcon(glyph, size: 19, color: NodeInk(context).ink),
            ),
          ),
        ),
      );

  Widget _testButton(bool busy, VoidCallback? tap) {
    final s = context.appLocalizations;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 88),
      child: PressRegion(
        onTap: busy ? null : tap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Center(
            widthFactor: 1,
            child: Text(
              busy ? s.nodeTesting : s.nodePing,
              style: AppTextStyle.custom(
                context,
                size: 14,
                leading: 18,
                weight: FontWeight.w500,
              ).copyWith(color: NodeInk(context).ink),
            ),
          ),
        ),
      ),
    );
  }

  Widget _backButton(String name, bool searching, bool wide) {
    final s = context.appLocalizations;
    return Tooltip(
      message: s.back,
      child: PressRegion(
        key: const ValueKey('group-back'),
        onTap: () {
          if (_current == name && searching == (_search != null)) {
            _back();
          }
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const GlyphIcon(AppGlyphs.chevronBack, size: 18),
              if (!wide &&
                  MediaQuery.sizeOf(context).width >= 380 &&
                  MediaQuery.textScalerOf(context).scale(16) < 20)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Text(
                    s.nodes,
                    style: AppTextStyle.subheadline
                        .of(context)
                        .copyWith(color: NodeInk(context).muted),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _panel(
    Group g,
    IrisLabelCatalog catalog,
    List<Group> visible,
    List<Group> groups,
    bool back,
    ValueChanged<String> switchTo,
  ) {
    final searching = _search == g.name;
    final query = _queries[g.name] ?? '';
    final s = context.appLocalizations;
    final wide = _wide;
    final testingAll = _testingAll;
    return Consumer(
      key: ValueKey(('detail', g.name, searching)),
      builder: (context, ref, _) => IrisNodesExpandedPanel(
        group: g,
        upstream: upstreamGroup(g, groups, catalog),
        header: (locate, test, busy) => Column(
          children: [
            Row(
              children: [
                if (back) _backButton(g.name, searching, wide),
                Expanded(
                  child: Text(
                    catalog.groupOf(g.name).text,
                    style: AppTextStyle.custom(
                      context,
                      size: 18,
                      leading: 23,
                      weight: FontWeight.w600,
                    ).copyWith(color: NodeInk(context).ink),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                _icon('node-search', s.search, Glyphs.search, () {
                  if (searching == (_search != null)) _toggleSearch();
                }),
                if (!searching) ...[
                  _icon(
                    'node-locate',
                    s.locateMember,
                    AppGlyphs.locate,
                    locate,
                  ),
                  if (wide) const _Filters(),
                  _testButton(busy || testingAll, test),
                ],
              ],
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: NodePolicy(
                group: g,
                upstream: isUpstreamGroup(g, groups, catalog),
              ),
            ),
            if (!wide && !searching)
              Row(
                children: [
                  Expanded(
                    child: _GroupTabs(
                      groups: groups,
                      catalog: catalog,
                      selected: g.name,
                      onSelect: switchTo,
                    ),
                  ),
                  const _Filters(),
                ],
              ),
          ],
        ),
        visibleGroup: visible.where((v) => v.name == g.name).firstOrNull ?? g,
        labelCatalog: catalog,
        searching: searching,
        toggleSearch: _toggleSearch,
        query: query,
        isPinned:
            g.type.isComputedSelected &&
            (ref.watch(proxyNameProvider(g.name))?.isNotEmpty ?? false),
        memberName: ref.watch(selectedProxyNameProvider(g.name)),
        effectiveNode: ref
            .watch(realSelectedProxyStateProvider(g.name))
            .proxyName,
        onQueryChanged: (q) => setState(() => _queries[g.name] = q),
        targets: groups.map((g) => g.name).toSet(),
        onEnter: (name) {
          if (_path.isEmpty) _path.add(g.name);
          _browse(name);
        },
      ),
    );
  }
}

class _GroupTabs extends StatefulWidget {
  const _GroupTabs({
    required this.groups,
    required this.catalog,
    required this.selected,
    required this.onSelect,
  });
  final List<Group> groups;
  final IrisLabelCatalog catalog;
  final String selected;
  final ValueChanged<String> onSelect;
  @override
  State<_GroupTabs> createState() => _GroupTabsState();
}

class _GroupTabsState extends State<_GroupTabs> {
  final _active = GlobalKey();
  @override
  void initState() {
    super.initState();
    _centerSelected();
  }

  @override
  void didUpdateWidget(_GroupTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) _centerSelected();
  }

  void _centerSelected() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final tab = _active.currentContext;
      if (tab == null) return;
      final target = tab.findRenderObject();
      if (target == null || !target.attached) return;
      Scrollable.of(tab).position.ensureVisible(target, alignment: .5);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = NodeInk(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: 18,
        children: [
          for (final g in widget.groups)
            Semantics(
              selected: g.name == widget.selected,
              button: true,
              child: PressRegion(
                key: g.name == widget.selected ? _active : ValueKey(g.name),
                onTap: () => widget.onSelect(g.name),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: g.name == widget.selected
                        ? Border(
                            bottom: BorderSide(
                              color: c.scheme.irisSignal,
                              width: 2,
                            ),
                          )
                        : null,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      widget.catalog.groupOf(g.name).text,
                      style:
                          AppTextStyle.custom(
                            context,
                            size: 14,
                            leading: 20,
                            weight: g.name == widget.selected
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ).copyWith(
                            color: g.name == widget.selected
                                ? c.block
                                : c.muted,
                          ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String _sortLabel(BuildContext context, ProxiesSortType type) {
  final s = context.appLocalizations;
  return switch (type) {
    ProxiesSortType.none => s.defaultText,
    ProxiesSortType.delay => s.delay,
    ProxiesSortType.name => s.name,
  };
}

class _Filters extends ConsumerWidget {
  const _Filters();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.appLocalizations;
    final style = ref.watch(proxiesStyleSettingProvider);
    final n =
        (style.sortType == ProxiesSortType.none ? 0 : 1) +
        (style.hideTimeoutProxies ? 1 : 0);
    return Tooltip(
      message: s.nodeFilters,
      child: PressRegion(
        key: const ValueKey('node-filters'),
        onTap: () => showNestedSheet<void>(
          context,
          builder: (_) => IrisBottomSheet(
            title: s.nodeFilters,
            closeLabel: s.done,
            child: Consumer(
              builder: (context, ref, _) {
                final state = ref.watch(proxiesStyleSettingProvider);
                final notifier = ref.read(proxiesStyleSettingProvider.notifier);
                final scheme = context.colorScheme;
                Widget choice(String label, bool selected, VoidCallback tap) =>
                    IrisListRow(
                      title: Text(label),
                      selected: selected,
                      trailing: selected
                          ? GlyphIcon(
                              AppGlyphs.check,
                              size: 16,
                              color: scheme.irisSignal,
                            )
                          : null,
                      onTap: tap,
                    );
                return SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      IrisSectionHeader(s.sortMembers, isFirst: true),
                      IrisGlazedSheet(
                        indentedDividers: false,
                        children: [
                          for (final type in ProxiesSortType.values)
                            choice(
                              _sortLabel(context, type),
                              state.sortType == type,
                              () => notifier.update(
                                (v) => v.copyWith(sortType: type),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      IrisGlazedSheet(
                        indentedDividers: false,
                        children: [
                          choice(
                            s.hideTimeoutProxies,
                            state.hideTimeoutProxies,
                            () => notifier.update(
                              (v) => v.copyWith(
                                hideTimeoutProxies: !v.hideTimeoutProxies,
                              ),
                            ),
                          ),
                          choice(
                            s.reset,
                            false,
                            () => notifier.update(
                              (v) => v.copyWith(
                                sortType: ProxiesSortType.none,
                                hideTimeoutProxies: false,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 4,
            children: [
              const GlyphIcon(AppGlyphs.filter, size: 18),
              if (n > 0)
                Semantics(
                  label: '$n',
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: ShapeDecoration(
                      shape: AppShape.circle,
                      color: context.colorScheme.irisSignal,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
