part of 'iris_nodes_panel.dart';

class _PanelActionRow extends StatelessWidget {
  const _PanelActionRow({
    required this.controller,
    required this.matchedCount,
    required this.isTesting,
    required this.onQueryChanged,
    required this.onTest,
  });

  final TextEditingController controller;
  final int matchedCount;
  final bool isTesting;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onTest;

  @override
  Widget build(BuildContext context) {
    final strings = context.appLocalizations;
    return Row(
      spacing: 6,
      children: [
        Expanded(
          child: SearchField(
            controller: controller,
            height: 44,
            autofocus: true,
            autocorrect: false,
            hintText: strings.search,
            fill: NodeInk(context).well,
            onChanged: onQueryChanged,
          ),
        ),
        Flexible(
          child: _PanelButton(
            label: strings.testMatched(matchedCount),
            glyph: AppGlyphs.speed,
            loading: isTesting,
            onPressed: isTesting || matchedCount == 0 ? null : onTest,
          ),
        ),
      ],
    );
  }
}

class _PanelButton extends StatelessWidget {
  const _PanelButton({
    required this.label,
    required this.onPressed,
    this.glyph,
    this.loading = false,
    this.color,
  });

  final String label;
  final VoidCallback? onPressed;
  final Glyph? glyph;
  final bool loading;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? NodeInk(context).ink;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      child: PressRegion(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 13),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              if (loading && !context.disableAnimations)
                ActivityIndicator(size: 14, color: fg)
              else if (glyph != null)
                GlyphIcon(glyph!, size: 14, color: fg),
              Flexible(
                child: Text(
                  label,
                  style: AppTextStyle.footnote.of(context).copyWith(color: fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InlineTextAction extends StatefulWidget {
  const _InlineTextAction({
    required this.label,
    required this.glyph,
    required this.onTap,
  });

  final String label;
  final Glyph glyph;
  final VoidCallback onTap;

  @override
  State<_InlineTextAction> createState() => _InlineTextActionState();
}

class _InlineTextActionState extends State<_InlineTextAction> {
  bool hover = false;
  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final ink = hover ? scheme.irisInk1 : scheme.irisInk2;
    final label = widget.label;
    return Semantics(
      button: true,
      label: label,
      child: PressRegion(
        onTap: widget.onTap,
        onHover: (value) => setState(() => hover = value),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 15),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 5,
            children: [
              NeonIcon(widget.glyph, size: 14, color: ink),
              Text(
                label,
                style: AppTextStyle.caption1
                    .of(context, emphasized: true)
                    .copyWith(color: ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleContextBar extends ConsumerStatefulWidget {
  const _RoleContextBar({
    super.key,
    required this.effectiveNode,
    required this.onOpenConnections,
  });

  final String? effectiveNode;
  final VoidCallback onOpenConnections;

  @override
  ConsumerState<_RoleContextBar> createState() => _RoleContextState();
}

class _RoleContextState extends ConsumerState<_RoleContextBar> {
  bool _requested = false;

  @override
  Widget build(BuildContext context) {
    final strings = context.appLocalizations;
    final scheme = context.colorScheme;
    final node = widget.effectiveNode;
    final entry = node == null
        ? null
        : ref.watch(
            outboundIpProbeProvider.select((state) => state.entryOf(node)),
          );
    final ipInfo = entry?.phase == ProbePhase.fresh ? entry?.value : null;
    final quality = !_requested || ipInfo == null
        ? null
        : ref.watch(ipQualityProvider(ipInfo.ip)).value;
    final org = switch (quality) {
      IpQuality(organization: final name?) when name.isNotEmpty => name,
      IpQuality(asn: final asn?) => 'AS$asn',
      _ => null,
    };
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: scheme.irisSurface,
        shape: IrisRadius.sheetShape(
          side: BorderSide(color: scheme.irisLineSurface, width: 1),
        ),
        shadows: IrisShadows.surface(scheme.brightness),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 15),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 6,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 6,
              children: [
                if (node != null)
                  _PanelButton(
                    label: strings.verifyOutboundIp,
                    glyph: AppGlyphs.location,
                    loading: entry?.isLoading ?? false,
                    onPressed: (entry?.isLoading ?? false)
                        ? null
                        : () {
                            setState(() => _requested = true);
                            ref.read(outboundIpProbeProvider.notifier).refresh([
                              node,
                            ]);
                          },
                  ),
                if (ipInfo != null)
                  PressRegion(
                    onTap: () => showIpQualitySheet(context, ip: ipInfo.ip),
                    child: Wrap(
                      spacing: 6,
                      children: [
                        if (ipInfo.countryCode.isNotEmpty)
                          IrisRegionBadge(ipInfo.countryCode.toUpperCase()),
                        Text(
                          ipInfo.ip,
                          style: AppTextStyle.caption1
                              .of(context, emphasized: true)
                              .toTabular
                              .copyWith(color: scheme.irisInk1),
                        ),
                        if (org != null)
                          Text(
                            org,
                            style: AppTextStyle.caption1
                                .of(context)
                                .copyWith(color: scheme.onSurfaceVariant),
                          ),
                      ],
                    ),
                  )
                else if (entry?.phase == ProbePhase.failed)
                  Text(
                    strings.serviceFailed,
                    style: AppTextStyle.caption1
                        .of(context, emphasized: true)
                        .copyWith(color: scheme.error),
                  ),
              ],
            ),
            _InlineTextAction(
              label: strings.checkInConnections,
              glyph: AppGlyphs.connections,
              onTap: widget.onOpenConnections,
            ),
          ],
        ),
      ),
    );
  }
}
