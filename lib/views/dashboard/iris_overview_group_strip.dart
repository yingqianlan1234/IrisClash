part of 'iris_overview_bands.dart';

class IrisGroupQuickStrip extends StatefulWidget {
  const IrisGroupQuickStrip({
    super.key,
    required this.groups,
    required this.wide,
    this.limit = 5,
    required this.onOpenGroup,
    required this.onAll,
    this.labelCatalog,
  });

  final List<Group> groups;
  final bool wide;
  final int limit;
  final ValueChanged<String> onOpenGroup;
  final VoidCallback onAll;
  final IrisLabelCatalog? labelCatalog;

  @override
  State<IrisGroupQuickStrip> createState() => _IrisGroupQuickStripState();
}

class _IrisGroupQuickStripState extends State<IrisGroupQuickStrip> {
  bool _hoverAll = false;
  ScrollController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= sheetScrollController(context);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Widget _buildHeader(BuildContext context, int total) {
    final scheme = context.colorScheme;
    final strings = context.appLocalizations;
    return SizedBox(
      height: 24,
      child: Row(
        spacing: 6,
        children: [
          Flexible(
            child: Text(
              strings.proxyGroupsShort,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.footnote
                  .of(context, emphasized: true)
                  .copyWith(color: scheme.irisInk2),
            ),
          ),
          Text(
            '$total',
            style: AppTextStyle.caption1
                .of(context)
                .toTabular
                .copyWith(color: scheme.irisInk3),
          ),
          const Spacer(),
          Flexible(
            child: PressRegion(
              onTap: widget.onAll,
              onHover: (hover) => setState(() => _hoverAll = hover),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  total > widget.limit
                      ? '${strings.connectionsAll} ${strings.proxyGroupsCount(total, total)} ›'
                      : '${strings.usageAllNodes} ›',
                  style: IrisTypography.smMedium(
                    context,
                    color: _hoverAll ? scheme.irisInk1 : scheme.irisInk2,
                  ).toTabular,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditingStrip(List<Group> groups, IrisLabelCatalog catalog) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => const LinearGradient(
        colors: [
          Color(0xffffffff),
          Color(0xffffffff),
          Color(0xffffffff),
          Color(0x00000000),
        ],
        stops: [0, .07, .88, 1],
      ).createShader(bounds),
      child: PrismListView(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        itemExtent: widget.wide ? 208 : 174,
        itemCount: groups.length,
        itemBuilder: (context, index) {
          final group = groups[index];
          return _GroupQuickCell(
            group: group,
            labelCatalog: catalog,
            onTap: () => widget.onOpenGroup(group.name),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final groups = widget.groups;
    final catalog =
        widget.labelCatalog ??
        resolveIrisLabelCatalog(
          groupNames: [for (final item in groups) item.name],
          nodesByGroup: {
            for (final item in groups)
              item.name: [for (final proxy in item.all) proxy.name],
          },
        );
    if (GlobeScope.of(context)?.change != null) {
      return _buildEditingStrip(groups, catalog);
    }
    final scheme = context.colorScheme;
    final strings = context.appLocalizations;
    final wide = widget.wide;
    final count = groups.length.clamp(0, widget.limit);
    final columns = wide ? 2 : 1;
    Widget line() =>
        SizedBox(height: 1, child: ColoredBox(color: scheme.irisLineHairline));
    return Padding(
      padding: wide
          ? const EdgeInsets.fromLTRB(16, 14, 16, 12)
          : const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(context, groups.length),
          const SizedBox(height: 10),
          line(),
          const SizedBox(height: 4),
          if (count == 0)
            Expanded(
              child: Center(
                child: Text(
                  strings.proxyGroupsAfterStart,
                  style: DashboardText.label(context),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          for (var i = 0; i < count; i += columns) ...[
            if (i > 0)
              Row(
                spacing: 24,
                children: [
                  for (var j = 0; j < columns; j++) Expanded(child: line()),
                ],
              ),
            SizedBox(
              height: 44,
              child: Row(
                spacing: 24,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = i; j < i + columns; j++)
                    Expanded(
                      child: j >= count
                          ? const SizedBox.shrink()
                          : _GroupQuickCell(
                              group: groups[j],
                              labelCatalog: catalog,
                              onTap: () => widget.onOpenGroup(groups[j].name),
                            ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _GroupQuickCell extends ConsumerWidget {
  const _GroupQuickCell({
    required this.group,
    required this.labelCatalog,
    required this.onTap,
  });

  final Group group;
  final IrisLabelCatalog labelCatalog;
  final VoidCallback onTap;

  Widget _buildEditingCell(
    BuildContext context,
    String node,
    int? delay,
    String delayText,
  ) {
    final scheme = context.colorScheme;
    return PressRegion(
      onTap: onTap,
      child: Padding(
        padding: GlobeScope.of(context)?.change != null
            ? EdgeInsets.zero
            : const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 1,
          children: [
            Row(
              spacing: 6,
              children: [
                Expanded(
                  child: Tooltip(
                    message: group.name,
                    child: IrisNameText(
                      group.name,
                      resolved: labelCatalog.groupOf(group.name),
                      showBadge: false,
                      style: DashboardText.label(context),
                    ),
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 52),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      delayText,
                      maxLines: 1,
                      style: AppTextStyle.caption2
                          .of(
                            context,
                            emphasized: scheme.isFastOrErrorDelay(delay),
                          )
                          .toTabular
                          .copyWith(
                            color: scheme.delayColor(delay) ?? scheme.irisInk3,
                          ),
                    ),
                  ),
                ),
              ],
            ),
            if (GlobeScope.of(context)?.layout.level('groups') != 'compact')
              IrisNameText(
                node.isEmpty ? '—' : node,
                resolved: node.isEmpty
                    ? null
                    : labelCatalog.nodeOf(node, groupName: group.name),
                style: AppTextStyle.subheadline
                    .of(context, emphasized: true)
                    .copyWith(color: scheme.onSurface),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = context.colorScheme;
    final strings = context.appLocalizations;
    final node = ref
        .watch(realSelectedProxyStateProvider(group.name))
        .proxyName;
    final delay = node.isEmpty
        ? null
        : ref.watch(delayProvider(proxyName: node, testUrl: group.testUrl));
    final delayText = delay == null || delay == 0
        ? '—'
        : delay < 0
        ? delayFailureText(delay, strings)
        : '$delay ms';
    if (GlobeScope.of(context)?.change != null) {
      return _buildEditingCell(context, node, delay, delayText);
    }
    return _BandAction(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: IrisNameText(
                group.name,
                resolved: labelCatalog.groupOf(group.name),
                style: AppTextStyle.custom(
                  context,
                  size: 14,
                  leading: 18,
                  weight: FontWeight.w500,
                ).copyWith(color: scheme.irisInk1),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 4,
              child: _nodeText(
                context,
                node.isEmpty ? '—' : node,
                node.isEmpty
                    ? null
                    : labelCatalog.nodeOf(node, groupName: group.name),
                false,
              ),
            ),
            SizedBox(
              width: 74,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                spacing: 6,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        delayText,
                        style: AppTextStyle.custom(
                          context,
                          size: 12,
                          leading: 16,
                          weight: FontWeight.w500,
                        ).toTabular.copyWith(color: scheme.delayColor(delay)),
                      ),
                    ),
                  ),
                  _arrow(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
