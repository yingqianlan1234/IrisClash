part of 'iris_nodes.dart';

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
                      style: AppTextStyle.custom(
                        context,
                        size: 14,
                        leading: 20,
                        weight: g.name == widget.selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ).copyWith(
                        color: g.name == widget.selected ? c.block : c.muted,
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
