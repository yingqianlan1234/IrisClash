import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/iris_optics.dart';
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

part 'iris_nodes_controls.dart';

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
  bool _showGroups = false;
  bool _global = false;
  bool _testingAll = false;
  double _drag = 0;
  final _history = <LocalHistoryEntry>[];
  ModalRoute<dynamic>? _route;
  bool _active = true;
  bool _wide = false;
  String? _current;
  String? _lastGroup;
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
    _showGroups = false;
    _global = false;
    _current = _search = null;
    _lastGroup = null;
    _trim(0);
    _path.clear();
    _queries.clear();
    _bucket = PageStorageBucket();
  }

  void _browse(String name, {bool replace = false}) {
    setState(() {
      _showGroups = false;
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
      _showGroups = false;
      _lastGroup = _path.removeLast();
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
      _showGroups = false;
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
        color: IrisPageGlass.tint(
          context,
          NodeInk(context).paper,
          GlassDepth.mode,
        ),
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
              SizedBox(width: 332, child: deck),
              ColoredBox(
                color: NodeInk(context).line,
                child: const SizedBox(width: 1.5),
              ),
              Expanded(child: NodeTransition(child: detail!)),
            ],
          )
        : detail ?? deck;
    final mobile = box.maxWidth <= 600;
    final x = _global ? 16.0 : 0.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        x,
        MediaQuery.paddingOf(context).top + (mobile ? 56 : 0),
        x,
        0,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: _wide ? double.infinity : 760),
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
    final selected =
        _current ??
        (groups.any((g) => g.name == _lastGroup) ? _lastGroup : primary.name);
    const depth = GlassDepth.mode;
    return IrisLens(
      key: const ValueKey('deck'),
      shape: AppShape.all(0),
      depth: depth,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: IrisPageGlass.tint(context, c.corridor, depth),
          border: Border.all(color: glassRim(c.dark)),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            _wide ? 12 : 16,
            _wide ? 8 : 0,
            _wide ? 12 : 16,
            0,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: Text(
                        s.nodes,
                        style: nodeStyle(context, 21, c.ink),
                      ),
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
              GroupSign(
                key: const ValueKey('primary-exit'),
                group: primary,
                upstream: upstreamGroup(primary, groups, catalog),
                hero: true,
                catalog: catalog,
                onTap: () => open(primary.name),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: c.line)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.proxyGroup,
                        style: nodeStyle(context, 13, c.ink),
                      ),
                    ),
                    Text(
                      '${groups.length}',
                      style: nodeStyle(context, 13, c.muted),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: CustomScrollView(
                  key: const PageStorageKey(('deck',)),
                  slivers: [
                    SliverPrismList(
                      itemCount: groups.length,
                      itemBuilder: (_, i) => GroupSign(
                        key: ValueKey('node-group-${groups[i].name}'),
                        group: groups[i],
                        isUpstream: isUpstreamGroup(groups[i], groups, catalog),
                        catalog: catalog,
                        upstream: upstreamGroup(groups[i], groups, catalog),
                        active: groups[i].name == selected,
                        onTap: () => open(groups[i].name),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: irisScrollBottomClearance(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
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
              child: Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: nodeBox(
                  NodeInk(context).surface,
                  NodeInk(context).line,
                  width: 1,
                ),
                child: GlyphIcon(glyph, size: 16, color: NodeInk(context).ink),
              ),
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
            child: Container(
              decoration: nodeBox(
                NodeInk(context).surface,
                NodeInk(context).line,
                width: 1,
              ),
              constraints: const BoxConstraints(minHeight: 32),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 5,
                children: [
                  GlyphIcon(
                    AppGlyphs.speed,
                    size: 15,
                    color: NodeInk(context).ink,
                  ),
                  Flexible(
                    child: Text(
                      busy ? s.nodeTesting : s.nodePing,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: nodeStyle(
                        context,
                        13,
                        NodeInk(context).ink,
                        FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _backButton(String name, bool searching) {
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
          child: const Center(
            widthFactor: 1,
            child: GlyphIcon(AppGlyphs.chevronBack, size: 18),
          ),
        ),
      ),
    );
  }

  Widget _relayBack(BuildContext context, String origin, String trail) {
    final s = context.appLocalizations;
    return PressRegion(
      key: const ValueKey('group-back'),
      onTap: _back,
      child: ColoredBox(
        color: const Color(0xff181816),
        child: CustomPaint(
          painter: const NodePattern(Color(0x14ffffff)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 6,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: nodeBox(
                      const Color(0x14ffffff),
                      const Color(0x59ffffff),
                      width: 1,
                      radius: 4,
                    ),
                    child: Text(
                      '← ${s.back} $origin',
                      style: nodeStyle(context, 13, NodeInk.white),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    '${s.nodeRelayTrace}  $trail',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: nodeStyle(
                      context,
                      13,
                      const Color(0xffd4d4cc),
                      FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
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
    final trail = _path.map((name) => catalog.groupOf(name).text).join(' → ');
    final origin = _path.length > 1 ? _path[_path.length - 2] : null;

    return Consumer(
      key: ValueKey(('detail', g.name, searching)),
      builder: (context, ref, _) => Padding(
        padding: EdgeInsets.fromLTRB(
          wide ? 24 : 16,
          wide ? 10 : 0,
          wide ? 24 : 16,
          0,
        ),
        child: IrisNodesExpandedPanel(
          group: g,
          upstream: upstreamGroup(g, groups, catalog),
          header: (locate, test, busy) => Column(
            children: [
              if (origin != null && !searching)
                _relayBack(context, catalog.groupOf(origin).text, trail),
              Row(
                children: [
                  if (back && (origin == null || searching))
                    _backButton(g.name, searching),
                  Expanded(
                    child: PressRegion(
                      key: const ValueKey('group-title'),
                      onTap: wide || searching
                          ? null
                          : () => setState(() => _showGroups = !_showGroups),
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              catalog.groupOf(g.name).text,
                              style: nodeStyle(
                                context,
                                wide ? 24 : 18,
                                NodeInk(context).ink,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (!wide && !searching)
                            const GlyphIcon(AppGlyphs.chevronDown, size: 12),
                        ],
                      ),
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
                    const _Filters(),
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
              if (!wide && !searching && _showGroups)
                _GroupTabs(
                  groups: groups,
                  catalog: catalog,
                  selected: g.name,
                  onSelect: switchTo,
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
      ),
    );
  }
}
