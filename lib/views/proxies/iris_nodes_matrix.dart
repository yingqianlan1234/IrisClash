import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/custom_proxy_names.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'card.dart';
import 'iris_node_frame.dart';

bool _isAddableProxy(Proxy proxy, {required bool isCustomProfile}) {
  return (proxy.providerName != null || !isCustomProfile) &&
      !reservedCustomProxyNames.contains(proxy.name) &&
      GroupTypeExtension.getGroupType(proxy.type) == null;
}

String nodeDescription(Proxy p) => [
  p.type,
  if (p.providerName?.trim().isNotEmpty ?? false) p.providerName!,
].join(' · ');

class IrisNodesHairlineMatrix extends StatelessWidget {
  const IrisNodesHairlineMatrix({
    super.key,
    required this.group,
    required this.proxies,
    required this.controller,
    required this.labelCatalog,
    required this.selected,
    required this.pulse,
  });

  final Group group;
  final List<Proxy> proxies;
  final ListController controller;
  final IrisLabelCatalog labelCatalog;
  final String? selected;
  final int pulse;

  @override
  Widget build(BuildContext context) => SliverPrismList(
    listController: controller,
    itemCount: proxies.length,
    itemBuilder: (context, index) {
      final p = proxies[index];
      final rule =
          index > 0 &&
          selected != p.name &&
          selected != proxies[index - 1].name;
      return DecoratedBox(
        decoration: BoxDecoration(
          border: rule
              ? Border(top: BorderSide(width: 0, color: NodeInk(context).line))
              : null,
        ),
        child: NodeCell(
          key: ValueKey('${group.name}.${p.name}'),
          group: group,
          proxy: p,
          labelCatalog: labelCatalog,
          pulse: selected == p.name ? pulse : 0,
        ),
      );
    },
  );
}

class NodeCell extends ConsumerStatefulWidget {
  const NodeCell({
    super.key,
    required this.group,
    required this.proxy,
    required this.labelCatalog,
    this.pulse = 0,
    this.onResult,
    this.subtitle,
  });

  final Group group;
  final Proxy proxy;
  final ValueChanged<VoidCallback>? onResult;
  final String? subtitle;
  final int pulse;
  final IrisLabelCatalog labelCatalog;

  @override
  ConsumerState<NodeCell> createState() => _NodeCellState();
}

class _NodeCellState extends ConsumerState<NodeCell> {
  void _select() {
    if (widget.onResult != null &&
        widget.group.type.isComputedSelected &&
        ref.read(proxyNameProvider(widget.group.name)) == widget.proxy.name) {
      return;
    }
    selectGroupProxy(
      ref,
      groupName: widget.group.name,
      groupType: widget.group.type,
      proxyName: widget.proxy.name,
    );
  }

  void _testSingle() {
    ref
        .read(proxiesActionProvider.notifier)
        .proxyDelayTest(widget.proxy, widget.group.testUrl);
  }

  List<PopupMenuItem> _menuItems(
    BuildContext context, {
    required bool inUse,
    required bool pinned,
    required bool addable,
  }) {
    final strings = context.appLocalizations;
    final group = widget.group;
    final proxy = widget.proxy;
    return [
      if (group.type == GroupType.Selector)
        PopupMenuItem(
          glyph: AppGlyphs.checkCircle,
          label: strings.select,
          checked: inUse,
          onPressed: _select,
        )
      else if (group.type.isComputedSelected)
        PopupMenuItem(
          glyph: AppGlyphs.pin,
          label: strings.preferred,
          checked: pinned,
          onPressed: _select,
        ),
      PopupMenuItem(
        glyph: AppGlyphs.speed,
        label: strings.delayTest,
        onPressed: _testSingle,
      ),
      if (addable)
        PopupMenuItem(
          glyph: AppGlyphs.listAdd,
          label: strings.addToLocalProxies,
          onPressed: () {
            final actions = ref.read(proxiesActionProvider.notifier);
            globalState.safeRun(() => actions.addToLocalProxies(proxy.name));
          },
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    final proxy = widget.proxy;
    final inUse = ref.watch(
      selectedProxyNameProvider(
        group.name,
      ).select((name) => name == proxy.name),
    );
    final pinned =
        group.type.isComputedSelected &&
        ref.watch(
          proxyNameProvider(group.name).select((name) => name == proxy.name),
        );
    final delay = ref.watch(
      delayProvider(proxyName: proxy.name, testUrl: group.testUrl),
    );
    final phase = ref.watch(
      delayTestPhaseProvider(proxyName: proxy.name, testUrl: group.testUrl),
    );
    final isCustomProfile = ref.watch(
      currentProfileProvider.select(
        (profile) => profile?.type == ProfileType.custom,
      ),
    );
    final subtitle = widget.subtitle ?? nodeDescription(proxy);
    final labelData = widget.labelCatalog.nodeOf(
      proxy.name,
      groupName: group.name,
    );
    return ContextMenuRegion(
      menuItems: _menuItems(
        context,
        inUse: inUse,
        pinned: pinned,
        addable: _isAddableProxy(proxy, isCustomProfile: isCustomProfile),
      ),
      child: Semantics(
        button: true,
        selected: inUse,
        label: '${labelData.text}, $subtitle',
        child: PressRegion(
          onTap: widget.onResult == null
              ? _select
              : () => widget.onResult!(_select),
          child: NodeFrame(
            active: inUse,
            pulse: widget.pulse,
            builder: (c) => Row(
              spacing: 6,
              children: [
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      vertical: MediaQuery.sizeOf(context).width > 600 ? 9 : 11,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          labelData.text,
                          style: AppTextStyle.callout
                              .of(context, emphasized: inUse)
                              .copyWith(
                                color: c.ink,
                                fontWeight: inUse ? FontWeight.w600 : null,
                              ),
                        ),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.footnote
                              .of(context)
                              .copyWith(color: c.muted),
                        ),
                      ],
                    ),
                  ),
                ),
                if (pinned) GlyphIcon(AppGlyphs.pin, size: 14, color: c.ink),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: 76,
                    maxWidth: 76,
                    minHeight: MediaQuery.sizeOf(context).width > 600 ? 56 : 60,
                  ),
                  child: Semantics(
                    button: true,
                    label: context.appLocalizations.delayTest,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: phase == null ? _testSingle : () {},
                      child: Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: NodeDelay(
                              colors: c,
                              delay: delay,
                              busy: phase != null,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
