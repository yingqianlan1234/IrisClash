import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'iris_node_frame.dart';

const _upstreamSuffix = '前置';

Group? upstreamGroup(
  Group group,
  List<Group> groups,
  IrisLabelCatalog catalog,
) {
  final expected = '${catalog.groupOf(group.name).text}$_upstreamSuffix';
  return groups
      .where((g) => catalog.groupOf(g.name).text == expected)
      .firstOrNull;
}

bool isUpstreamGroup(
  Group group,
  List<Group> groups,
  IrisLabelCatalog catalog,
) {
  final name = catalog.groupOf(group.name).text;
  if (!name.endsWith(_upstreamSuffix)) return false;
  final main = name.substring(0, name.length - _upstreamSuffix.length);
  return groups.any(
    (g) =>
        catalog.groupOf(g.name).text == main &&
        upstreamGroup(g, groups, catalog)?.name == group.name,
  );
}

String policyText(BuildContext context, GroupType type) {
  final s = context.appLocalizations;
  return switch (type) {
    GroupType.Selector => s.nodePolicyManual,
    GroupType.Fallback => s.nodePolicyFailover,
    GroupType.Smart => s.nodePolicySmart,
    GroupType.URLTest => s.nodePolicyTest,
    GroupType.LoadBalance => s.nodePolicyBalance,
    GroupType.Relay => s.nodePolicyRelay,
  };
}

class NodePolicy extends StatelessWidget {
  const NodePolicy({
    super.key,
    required this.group,
    required this.upstream,
    this.singleLine = false,
  });
  final Group group;
  final bool upstream;
  final bool singleLine;

  @override
  Widget build(BuildContext context) {
    final s = context.appLocalizations;
    final policy = policyText(context, group.type);
    final style = nodeStyle(
      context,
      13.5,
      NodeInk(context).muted,
      FontWeight.w500,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          policy,
          style: style,
          maxLines: singleLine ? 1 : null,
          overflow: singleLine ? TextOverflow.ellipsis : null,
        ),
        if (upstream)
          Text(
            s.nodePolicyUpstream,
            style: style,
            maxLines: singleLine ? 1 : null,
            overflow: singleLine ? TextOverflow.ellipsis : null,
          ),
      ],
    );
  }
}

class GroupSign extends ConsumerWidget {
  const GroupSign({
    super.key,
    required this.group,
    required this.catalog,
    required this.onTap,
    this.upstream,
    this.prefix,
    this.isUpstream = false,
    this.hero = false,
    this.active = false,
  });
  final Group group;
  final Group? upstream;
  final String? prefix;
  final IrisLabelCatalog catalog;
  final bool hero, active, isUpstream;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.appLocalizations;
    final c = NodeInk(context, inverse: hero || active);
    final member = ref.watch(selectedProxyNameProvider(group.name));
    final exit = ref
        .watch(realSelectedProxyStateProvider(group.name))
        .proxyName;
    final title = catalog.groupOf(group.name).text;
    final node = exit.isEmpty
        ? '—'
        : catalog.nodeOf(exit, groupName: group.name).text;
    final nested = member != null && member.isNotEmpty && member != exit
        ? catalog.groupOf(member).text
        : null;
    final pre = upstream;
    final failed =
        pre != null &&
        (ref.watch(delayProvider(proxyName: pre.name, testUrl: pre.testUrl)) ??
                0) <
            0;
    final delay = failed
        ? -1
        : ref.watch(
            delayProvider(proxyName: group.name, testUrl: group.testUrl),
          );
    final busy =
        ref.watch(
              delayTestPhaseProvider(
                proxyName: group.name,
                testUrl: group.testUrl,
              ),
            ) !=
            null ||
        pre != null &&
            ref.watch(
                  delayTestPhaseProvider(
                    proxyName: pre.name,
                    testUrl: pre.testUrl,
                  ),
                ) !=
                null;
    final mode = policyText(context, group.type).split(' · ').first;
    final pinned =
        group.type.isComputedSelected &&
        (ref.watch(proxyNameProvider(group.name))?.isNotEmpty ?? false);
    final reading = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: hero ? 124 : 90),
      child: NodeDelay(
        colors: c,
        delay: delay,
        busy: busy,
        large: hero,
        compact: !hero,
        upstream: !hero && failed,
      ),
    );
    return Semantics(
      button: true,
      selected: active,
      label: '${s.enterGroup} $title',
      child: PressRegion(
        onTap: onTap,
        child: Padding(
          padding: hero
              ? const EdgeInsets.only(top: 6, bottom: 14)
              : const EdgeInsets.symmetric(vertical: 3),
          child: NodeSurface(
            active: hero || active,
            hero: hero,
            group: !hero,
            child: Padding(
              padding: hero
                  ? const EdgeInsets.fromLTRB(15, 14, 15, 13)
                  : const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
              child: hero
                  ? _heroContent(
                      context,
                      c,
                      title,
                      node,
                      nested,
                      reading,
                      mode,
                      pinned: pinned,
                      busy: busy,
                      delay: delay,
                    )
                  : _groupContent(
                      context,
                      c,
                      title,
                      node,
                      nested,
                      reading,
                      mode,
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _line(String value, TextStyle style) =>
      Text(value, style: style, maxLines: 1, overflow: TextOverflow.ellipsis);

  Widget _heroContent(
    BuildContext context,
    NodeInk c,
    String title,
    String node,
    String? nested,
    Widget reading,
    String mode, {
    required bool pinned,
    required bool busy,
    required int? delay,
  }) {
    final s = context.appLocalizations;
    final small = nodeStyle(context, 13, c.muted, FontWeight.w600);
    final mobile = MediaQuery.sizeOf(context).width <= 600;
    final status = busy
        ? s.nodeTesting
        : switch (delay) {
            null || 0 => s.nodeUntested,
            < 0 => s.serviceUnavailable,
            >= 600 => s.nodeSlow,
            _ => s.nodeClear,
          };
    final tone = c.latency(busy ? null : delay);
    return Column(
      spacing: 10,
      children: [
        Row(
          spacing: 6,
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: '${s.tailnetCurrentExit} · ',
                  children: [
                    TextSpan(
                      text: title,
                      style: nodeStyle(context, 13, c.ink, FontWeight.w700),
                    ),
                  ],
                ),
                style: small,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            StatusDot(color: tone, hollow: !busy && (delay ?? 0) < 0),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 100),
              child: _line(status, small.copyWith(color: tone)),
            ),
          ],
        ),
        Row(
          spacing: 12,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 5,
                children: [
                  Text(
                    node,
                    style: nodeStyle(context, mobile ? 16.5 : 18, c.ink),
                  ),
                  _line(
                    nested == null
                        ? '${s.nodeDirectExit} · ${pinned ? s.nodePinned : mode}'
                        : '$title → $nested → ${s.nodeFinalExit}',
                    nodeStyle(context, 12.5, c.muted, FontWeight.w600),
                  ),
                ],
              ),
            ),
            reading,
          ],
        ),
      ],
    );
  }

  Widget _groupContent(
    BuildContext context,
    NodeInk c,
    String title,
    String node,
    String? nested,
    Widget reading,
    String mode,
  ) {
    final s = context.appLocalizations;
    final small = nodeStyle(context, 13, c.muted, FontWeight.w600);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Row(
          spacing: 7,
          children: [
            Container(
              width: active ? 7 : 6,
              height: active ? 7 : 6,
              decoration: ShapeDecoration(
                shape: AppShape.all(1.5),
                color: active ? c.ink : const Color(0xffb8b8b0),
              ),
            ),
            Expanded(
              child: _line(
                prefix == null ? title : '$prefix · $title',
                nodeStyle(context, 15, c.ink),
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.textScalerOf(context).scale(13) > 17
                    ? 55
                    : 86,
              ),
              child: _line(
                mode,
                nodeStyle(context, 12.5, c.muted, FontWeight.w600),
              ),
            ),
            reading,
            GlyphIcon(AppGlyphs.chevronForward, size: 14, color: c.ink),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(left: 13),
          child: Row(
            spacing: 5,
            children: [
              if (nested != null)
                GlyphIcon(AppGlyphs.connections, size: 14, color: c.ink),
              Expanded(
                child: _line(nested == null ? node : '$nested → $node', small),
              ),
            ],
          ),
        ),
        if (isUpstream) _line(s.nodePolicyUpstream, small),
      ],
    );
  }
}
