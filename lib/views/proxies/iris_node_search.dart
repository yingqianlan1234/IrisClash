import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'iris_node_deck.dart';
import 'iris_node_frame.dart';
import 'iris_nodes_matrix.dart';
import 'iris_nodes_panel.dart';

class NodeSearch extends ConsumerStatefulWidget {
  const NodeSearch({
    super.key,
    required this.groups,
    required this.catalog,
    required this.onOpen,
    required this.onBack,
  });
  final List<Group> groups;
  final IrisLabelCatalog catalog;
  final ValueChanged<String> onOpen;
  final VoidCallback onBack;
  @override
  ConsumerState<NodeSearch> createState() => _SearchState();
}

class _SearchState extends ConsumerState<NodeSearch> {
  final _input = TextEditingController();
  late final _scroll = sheetScrollController(context);
  bool _opening = false;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _change(String text) {
    if (_input.text != text) {
      _input.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = NodeInk(context);
    final s = context.appLocalizations;
    final q = _input.text.trim().toLowerCase();
    return Column(
      children: [
        Row(
          children: [
            Tooltip(
              message: s.back,
              child: PressRegion(
                onTap: widget.onBack,
                child: const SizedBox.square(
                  dimension: 44,
                  child: Center(child: GlyphIcon(AppGlyphs.chevronBack)),
                ),
              ),
            ),
            Expanded(
              child: SearchField(
                controller: _input,
                autofocus: true,
                autocorrect: false,
                hintText: s.nodeFind,
                fill: c.well,
                height: 44,
                onChanged: _change,
              ),
            ),
          ],
        ),
        Expanded(
          child: CustomScrollView(
            controller: _scroll,
            slivers: [
              if (q.isEmpty)
                SliverToBoxAdapter(child: _quick(c))
              else
                ..._results(q, c),
              SliverToBoxAdapter(
                child: SizedBox(height: irisScrollBottomClearance(context)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _quick(NodeInk c) {
    final s = context.appLocalizations;
    final small = AppTextStyle.footnote.of(context).copyWith(color: c.muted);
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Text(s.nodeKeywords, style: small),
          Wrap(
            spacing: 18,
            children: [
              for (final word in [
                s.nodeSingapore,
                s.nodeResidential,
                'aws',
                'AnyTLS',
                s.timeout,
                'Telegram',
              ])
                PressRegion(
                  onTap: () => _change(word),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      word,
                      style: AppTextStyle.subheadline
                          .of(context)
                          .copyWith(color: c.ink),
                    ),
                  ),
                ),
            ],
          ),
          Text(s.nodeQuickGroups, style: small),
          for (final g in widget.groups.take(3))
            GroupSign(
              group: g,
              isUpstream: isUpstreamGroup(g, widget.groups, widget.catalog),
              catalog: widget.catalog,
              upstream: upstreamGroup(g, widget.groups, widget.catalog),
              onTap: () => widget.onOpen(g.name),
            ),
        ],
      ),
    );
  }

  List<Widget> _results(String q, NodeInk c) {
    final s = context.appLocalizations;
    final timeout =
        s.timeout.toLowerCase().contains(q) || 'timeout'.contains(q);
    final delays = timeout ? ref.watch(delayDataSourceProvider) : null;
    final all = ref.watch(groupsProvider);
    final selected = ref.watch(selectedMapProvider);
    final fallback = ref.watch(realTestUrlProvider());
    final catalog = widget.catalog;
    final byName = {
      for (final group in all)
        for (final item in group.all) item.name: item,
    };
    final result = <Widget>[];
    for (final g in widget.groups) {
      final groupHit =
          g.name.toLowerCase().contains(q) ||
          catalog.groupOf(g.name).text.toLowerCase().contains(q);
      final rows = <(Proxy, String?)>[];
      for (final p in g.all) {
        final nested = all.getGroup(p.name);
        final resolved = nested == null
            ? null
            : computeRealSelectedProxyState(
                p.name,
                groups: all,
                selectedMap: selected,
              );
        final exit = resolved?.proxyName ?? p.name;
        final url = (resolved?.testUrl).takeFirstValid([g.testUrl, fallback]);
        final target = nested == null ? null : byName[exit];
        if (groupHit ||
            matchesGroupQuery(
              p,
              catalog.nodeOf(p.name, groupName: g.name),
              q,
            ) ||
            target != null &&
                matchesGroupQuery(target, catalog.nodeOf(exit), q) ||
            delays?[url]?[exit] == delayTimedOutValue) {
          rows.add((
            p,
            nested == null
                ? null
                : '${s.proxyGroup} · ${catalog.nodeOf(exit).text}',
          ));
        }
      }
      if (rows.isEmpty) continue;
      result.add(
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 20, bottom: 6),
            child: Text(
              '${catalog.groupOf(g.name).text} · ${rows.length}',
              style: AppTextStyle.footnote.of(context).copyWith(color: c.muted),
            ),
          ),
        ),
      );
      result.add(
        SliverPrismList(
          itemCount: rows.length,
          itemBuilder: (_, i) {
            final (p, subtitle) = rows[i];
            return NodeCell(
              key: ValueKey((g.name, p.name)),
              group: g,
              proxy: p,
              labelCatalog: catalog,
              subtitle: subtitle,
              onResult: (select) {
                if (_opening) return;
                _opening = true;
                select();
                widget.onOpen(g.name);
              },
            );
          },
        ),
      );
    }
    if (result.isEmpty) {
      result.add(
        SliverToBoxAdapter(
          child: Column(
            children: [
              const SizedBox(height: 56),
              Text(s.noNodeMatch),
              PressRegion(
                onTap: () => _change(''),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(s.clearFilter),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return result;
  }
}
