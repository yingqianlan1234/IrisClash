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
    final policy = switch (group.type) {
      GroupType.Selector => s.nodePolicyManual,
      GroupType.Fallback => s.nodePolicyFailover,
      GroupType.Smart => s.nodePolicySmart,
      GroupType.URLTest => s.nodePolicyTest,
      GroupType.LoadBalance => s.nodePolicyBalance,
      GroupType.Relay => s.nodePolicyRelay,
    };
    final style = AppTextStyle.caption1
        .of(context)
        .copyWith(color: NodeInk(context).muted);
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
    final c = NodeInk(context);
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
    final small = AppTextStyle.footnote.of(context).copyWith(color: c.muted);
    final reading = NodeDelay(
      colors: c,
      delay: delay,
      busy: busy,
      large: hero,
      upstream: !hero && failed,
    );
    final label = Text(
      !hero && nested != null ? '$nested · $node' : node,
      style: hero
          ? AppTextStyle.pageTitle.of(context).copyWith(color: c.ink)
          : small,
    );
    final inner = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 70),
      child: Padding(
        padding: hero
            ? const EdgeInsets.fromLTRB(16, 16, 16, 18)
            : const EdgeInsets.symmetric(horizontal: 6, vertical: 13),
        child: hero
            ? _hero(context, title, nested, delay, busy, label, reading)
            : _row(context, c, title, label, reading),
      ),
    );
    return Semantics(
      button: true,
      selected: active,
      label: '${s.enterGroup} $title',
      child: PressRegion(
        onTap: onTap,
        child: hero
            ? _heroFrame(context, c, inner)
            : !active
            ? inner
            : DecoratedBox(
                decoration: ShapeDecoration(
                  shape: IrisRadius.trackShape(),
                  color: c.surface,
                ),
                child: Stack(
                  alignment: AlignmentDirectional.centerStart,
                  children: [
                    inner,
                    Container(
                      width: 2,
                      height: 20,
                      decoration: ShapeDecoration(
                        shape: AppShape.full,
                        color: c.scheme.irisSignal,
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _heroFrame(BuildContext context, NodeInk c, Widget child) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 16),
    child: DecoratedBox(
      decoration: ShapeDecoration(
        color: c.surface,
        shape: IrisRadius.sheetShape(
          side: BorderSide(
            color: context.colorScheme.irisLineSurface,
            width: 1,
          ),
        ),
        shadows: IrisShadows.surface(context.colorScheme.brightness),
      ),
      child: ClipRSuperellipse(
        borderRadius: IrisRadius.sheetRadius,
        child: child,
      ),
    ),
  );

  Widget _row(
    BuildContext context,
    NodeInk c,
    String title,
    Widget label,
    Widget reading,
  ) => Row(
    spacing: 8,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 3,
          children: [
            Text(
              prefix == null ? title : '$prefix · $title',
              style: AppTextStyle.callout
                  .of(context, emphasized: active)
                  .copyWith(color: c.ink),
            ),
            NodePolicy(group: group, upstream: isUpstream, singleLine: true),
            label,
          ],
        ),
      ),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 104),
        child: reading,
      ),
      AnimatedSlide(
        duration: context.motionDuration(IrisMotion.feedback),
        offset: active ? const Offset(.2, 0) : Offset.zero,
        child: GlyphIcon(
          AppGlyphs.chevronForward,
          size: 14,
          color: active ? c.scheme.irisSignal : c.muted,
        ),
      ),
    ],
  );

  Widget _hero(
    BuildContext context,
    String title,
    String? nested,
    int? delay,
    bool busy,
    Widget label,
    Widget reading,
  ) {
    final c = NodeInk(context);
    final s = context.appLocalizations;
    final status = busy
        ? s.nodeTesting
        : switch (delay) {
            null || 0 => s.nodeUntested,
            < 0 => s.serviceUnavailable,
            >= 600 => s.nodeSlow,
            _ => s.nodeClear,
          };
    final tone = c.latency(busy ? null : delay);
    final small = AppTextStyle.footnote.of(context).copyWith(color: c.muted);
    return Column(
      spacing: 10,
      children: [
        Row(
          spacing: 6,
          children: [
            Expanded(
              child: Text(
                [s.tailnetCurrentExit, title, ?nested].join(' · '),
                style: small,
              ),
            ),
            StatusDot(color: tone, hollow: !busy && (delay ?? 0) < 0),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 100),
              child: Text(status, style: small.copyWith(color: tone)),
            ),
          ],
        ),
        Row(
          spacing: 12,
          children: [
            Expanded(child: label),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 132),
              child: reading,
            ),
          ],
        ),
      ],
    );
  }
}

class DotRule extends CustomPainter {
  DotRule(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.14)
      ..strokeWidth = 1;
    final y = size.height / 2;
    canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
  }

  @override
  bool shouldRepaint(DotRule oldDelegate) => color != oldDelegate.color;
}
