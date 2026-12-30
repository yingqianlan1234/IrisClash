part of 'iris_nodes_panel.dart';

Widget _relayPrimary(
  BuildContext context,
  NodeInk c,
  String title,
  Group? target,
  VoidCallback? open, {
  required bool selected,
}) {
  final s = context.appLocalizations;
  final available = open != null;
  return Semantics(
    button: true,
    enabled: available,
    label: '${s.enterGroup} $title',
    child: PressRegion(
      onTap: open,
      child: Row(
        spacing: 12,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: nodeBox(
              NodeInk.white,
              selected ? NodeInk.white : NodeInk.black,
              radius: 6,
            ),
            child: const Center(
              child: GlyphIcon(
                AppGlyphs.connections,
                size: 19,
                color: NodeInk.black,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(title, style: nodeStyle(context, 16, c.ink)),
                    if (target != null)
                      Text(
                        '${s.proxyGroup} · ${policyText(context, target.type).split(' · ').first}',
                        style: nodeStyle(context, 13, c.muted, FontWeight.w600),
                      ),
                  ],
                ),
                Text(
                  available
                      ? '${s.nodeInspect(title)} →'
                      : s.serviceUnavailable,
                  style: nodeStyle(context, 13, c.ink, FontWeight.w700)
                      .copyWith(
                        decoration: available ? TextDecoration.underline : null,
                        decorationColor: c.ink,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _relayButton(
  BuildContext context,
  String title,
  VoidCallback choose, {
  required bool selected,
  required bool pinned,
  required bool computed,
}) {
  final s = context.appLocalizations;
  return Semantics(
    label: '${s.useAsExit} $title',
    selected: selected,
    button: true,
    child: PressRegion(
      onTap: choose,
      child: Container(
        decoration: nodeBox(
          NodeInk.white,
          selected ? NodeInk.white : NodeInk.black,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 5,
          children: [
            GlyphIcon(
              pinned && selected ? AppGlyphs.check : AppGlyphs.pin,
              size: 14,
              color: NodeInk.black,
            ),
            Flexible(
              child: Text(
                computed
                    ? (pinned ? s.nodeRelayPinned : s.pinGroup)
                    : s.useGroup,
                style: nodeStyle(context, 13, NodeInk.black),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _relayLayout(
  NodeInk c, {
  required Widget primary,
  required Widget button,
  required Widget latency,
  required VoidCallback? open,
  required bool selected,
  required String title,
  required String source,
  required String finalName,
}) => LayoutBuilder(
  builder: (context, box) {
    final mobile =
        box.maxWidth < 480 || MediaQuery.textScalerOf(context).scale(13) > 17;
    final actions = Row(
      mainAxisSize: mobile ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      spacing: 12,
      children: [
        if (open != null) latency,
        Flexible(child: button),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: mobile
              ? const EdgeInsets.fromLTRB(13, 12, 13, 10)
              : const EdgeInsets.fromLTRB(16, 13, 16, 11),
          child: mobile
              ? Column(
                  spacing: 8,
                  children: [
                    primary,
                    ColoredBox(
                      color: c.line,
                      child: const SizedBox(height: 1, width: double.infinity),
                    ),
                    actions,
                  ],
                )
              : Row(
                  spacing: 12,
                  children: [
                    Expanded(child: primary),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: box.maxWidth * .49),
                      child: actions,
                    ),
                  ],
                ),
        ),

        _relayChain(
          context,
          c,
          open,
          title,
          source,
          finalName,
          mobile: mobile,
          selected: selected,
        ),
      ],
    );
  },
);

Widget _relayChain(
  BuildContext context,
  NodeInk c,
  VoidCallback? open,
  String title,
  String source,
  String finalName, {
  required bool mobile,
  required bool selected,
}) {
  final s = context.appLocalizations;
  final small = nodeStyle(context, 13, c.muted, FontWeight.w700);
  return CustomPaint(
    foregroundPainter: NodePattern(c.muted, dash: true),
    child: PressRegion(
      onTap: open,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: mobile ? 13 : 16,
          vertical: mobile ? 9 : 10,
        ),
        color: selected
            ? const Color(0x14ffffff)
            : c.surface.withValues(alpha: .86),
        child: Wrap(
          spacing: mobile ? 6 : 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(s.nodeChain, style: small),
            Text(source, style: small.copyWith(color: c.ink)),
            Text('→ ${s.nodeRelayVia} →', style: small),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: nodeBox(
                selected ? const Color(0x24ffffff) : c.surface,
                c.muted,
                width: 1,
                radius: 4,
              ),
              child: Text(title, style: nodeStyle(context, 13, c.ink)),
            ),
            Text('→ ${s.nodeFinalExit} →', style: small),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: ShapeDecoration(shape: AppShape.xs, color: c.ink),
              child: Text(
                finalName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: nodeStyle(
                  context,
                  13,
                  selected || c.dark ? NodeInk.black : NodeInk.white,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
