import 'package:fl_clash/ui/iris_optics.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import 'icons/icons.dart';
import 'iris_motion.dart';
import 'iris_theme.dart';
import 'iris_tokens.dart';

enum IrisIconTone { neutral, accent, secondary, warn, danger }

class IrisIconWell extends StatelessWidget {
  const IrisIconWell({
    super.key,
    required this.glyph,
    this.tone = IrisIconTone.neutral,
    this.useNeon = false,
  });

  final Glyph glyph;
  final IrisIconTone tone;
  final bool useNeon;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final (bg, fg) = switch (tone) {
      IrisIconTone.neutral ||
      IrisIconTone.accent ||
      IrisIconTone.secondary => (scheme.irisWell, scheme.irisInk2),
      IrisIconTone.warn => (scheme.irisWarnTint, scheme.irisWarn),
      IrisIconTone.danger => (scheme.irisDangerTint, scheme.irisDanger),
    };
    return SizedBox.square(
      dimension: IrisSpace.iconSlot,
      child: DecoratedBox(
        decoration: ShapeDecoration(color: bg, shape: IrisRadius.iconShape()),
        child: Center(
          child: useNeon
              ? NeonIcon(glyph, size: 17, color: fg)
              : GlyphIcon(glyph, size: 17, color: fg),
        ),
      ),
    );
  }
}

class IrisSectionHeader extends StatelessWidget {
  const IrisSectionHeader(this.title, {super.key, this.isFirst = false});

  final String title;
  final bool isFirst;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        IrisSpace.pageX + 4,
        isFirst ? IrisSpace.sectionTopFirst : IrisSpace.sectionTop,
        IrisSpace.pageX + 4,
        IrisSpace.sectionBottom,
      ),
      child: Text(
        title,
        style: IrisTypography.sm(
          context,
          emphasized: true,
          color: scheme.irisInk2,
        ).copyWith(letterSpacing: 0.13),
      ),
    );
  }
}

class IrisSheetDivider extends StatelessWidget {
  const IrisSheetDivider({super.key, this.indented = true});

  final bool indented;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: indented ? IrisSpace.dividerInset : IrisSpace.rowX,
        end: IrisSpace.rowX,
      ),
      child: ColoredBox(
        color: context.colorScheme.irisLineHairline,
        child: const SizedBox(height: 1, width: double.infinity),
      ),
    );
  }
}

class IrisGlazedSheet extends StatelessWidget {
  const IrisGlazedSheet({
    super.key,
    required this.children,
    this.margin,
    this.accentRailColor,
    this.indentedDividers = true,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry? margin;
  final Color? accentRailColor;
  final bool indentedDividers;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) IrisSheetDivider(indented: indentedDividers),
          children[i],
        ],
      ],
    );
    final framed = IrisLens(
      enabled: IrisPageGlass.of(context),
      shape: IrisRadius.sheetShape(),
      child: DecoratedBox(
        decoration: IrisPageGlass.of(context)
            ? IrisPageGlass.panel(context, IrisRadius.sheetShape())
            : ShapeDecoration(
                color: scheme.irisSurface,
                shape: IrisRadius.sheetShape(
                  side: BorderSide(color: scheme.irisLineSurface, width: 1),
                ),
                shadows: IrisShadows.surface(scheme.brightness),
              ),
        child: ClipRSuperellipse(
          borderRadius: IrisRadius.sheetRadius,
          child: SurfaceScope(
            level: SurfaceLevel.card,
            child: accentRailColor == null
                ? body
                : Stack(
                    children: [
                      body,
                      PositionedDirectional(
                        start: 0,
                        top: 16,
                        bottom: 16,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: ShapeDecoration(
                              color: accentRailColor,
                              shape: const RoundedSuperellipseBorder(
                                borderRadius:
                                    BorderRadiusDirectional.horizontal(
                                      end: Radius.circular(3),
                                    ),
                              ),
                            ),
                            child: const SizedBox(width: 3),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
    return Padding(
      padding:
          margin ?? const EdgeInsets.symmetric(horizontal: IrisSpace.pageX),
      child: framed,
    );
  }
}

class IrisDetentSwitch extends StatefulWidget {
  const IrisDetentSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? semanticLabel;

  @override
  State<IrisDetentSwitch> createState() => _IrisDetentSwitchState();
}

class _IrisDetentSwitchState extends State<IrisDetentSwitch> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final enabled = widget.onChanged != null;
    final on = widget.value;
    final duration = context.motionDuration(IrisMotion.mid);
    final trackColor = on ? scheme.irisInk1 : scheme.irisWell;
    final borderColor = on ? scheme.irisInk1 : scheme.irisLineSurface;
    final puckColor = on ? scheme.irisOnAccent : scheme.irisSurface;
    final switchBody = AnimatedContainer(
      duration: duration,
      curve: IrisMotion.springCurve,
      width: 48,
      height: 28,
      padding: const EdgeInsets.all(2),
      decoration: ShapeDecoration(
        color: enabled ? trackColor : trackColor.withValues(alpha: 0.45),
        shape: IrisRadius.pillShape(
          side: BorderSide(
            color: enabled ? borderColor : borderColor.withValues(alpha: 0.45),
            width: 1,
          ),
        ),
      ),
      child: AnimatedAlign(
        duration: duration,
        curve: IrisMotion.springCurve,
        alignment: on
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: AnimatedContainer(
          duration: context.motionDuration(const Duration(milliseconds: 140)),
          curve: IrisMotion.springCurve,
          width: _pressed && enabled && !context.disableAnimations ? 25 : 22,
          height: 22,
          decoration: ShapeDecoration(
            color: puckColor,
            shape: AppShape.full,
            shadows: IrisShadows.thumb(scheme.brightness),
          ),
        ),
      ),
    );
    return Semantics(
      toggled: on,
      enabled: enabled,
      label: widget.semanticLabel,
      child: PressRegion(
        onTap: enabled ? () => widget.onChanged!(!on) : null,
        onPressChange: (down) {
          if (mounted) setState(() => _pressed = down);
        },
        child: switchBody,
      ),
    );
  }
}

class IrisStackedSegmentedRow<T> extends StatelessWidget {
  const IrisStackedSegmentedRow({
    super.key,
    required this.leading,
    required this.title,
    required this.value,
    required this.segments,
    required this.onChanged,
    this.summary,
  });

  final Widget leading;
  final String title;
  final T value;
  final List<(T, String)> segments;
  final ValueChanged<T> onChanged;
  final String? summary;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final inline = box.maxWidth >= 600;
        final heading = Row(
          spacing: IrisSpace.iconGap,
          children: [
            leading,
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                spacing: 10,
                children: [
                  Flexible(
                    child: Text(
                      title,
                      maxLines: 1,
                      softWrap: false,
                      style: IrisTypography.md(context),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (summary != null && summary!.isNotEmpty)
                    Expanded(
                      child: Text(
                        summary!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: IrisTypography.sm(
                          context,
                          color: scheme.irisInk3,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
        final control = segments.isEmpty
            ? null
            : Semantics(
                container: true,
                label: title,
                child: IrisSegments<T>(
                  segments: segments,
                  value: value,
                  onChanged: onChanged,
                  height: inline ? 34 : IrisSpace.segTrackHeight,
                ),
              );
        return Padding(
          padding: EdgeInsets.symmetric(
            horizontal: IrisSpace.rowX,
            vertical: inline ? 11 : IrisSpace.rowY,
          ),
          child: inline
              ? Row(
                  spacing: 16,
                  children: [
                    Expanded(child: heading),
                    if (control != null) SizedBox(width: 240, child: control),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: IrisSpace.stackedGap,
                  children: [heading, ?control],
                ),
        );
      },
    );
  }
}

class IrisSegments<T> extends StatelessWidget {
  const IrisSegments({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
    this.height,
  });
  final List<(T, String)> segments;
  final T value;
  final ValueChanged<T> onChanged;
  final double? height;
  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final height =
        this.height ?? (MediaQuery.sizeOf(context).width > 600 ? 36.0 : 38.0);
    final count = segments.length;
    if (count == 0) return const SizedBox.shrink();
    final index = segments
        .indexWhere((segment) => segment.$1 == value)
        .clamp(0, count - 1);
    final alignX = count <= 1 ? 0.0 : (2.0 * index / (count - 1)) - 1.0;
    final duration = context.motionDuration(IrisMotion.mid);

    final track = DecoratedBox(
      decoration: ShapeDecoration(
        color: scheme.irisWell,
        shape: IrisRadius.trackShape(
          side: BorderSide(color: scheme.irisLineHairline, width: 1),
        ),
      ),
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.all(IrisSpace.segTrackPadding),
          child: Stack(
            fit: StackFit.expand,
            children: [
              IgnorePointer(
                child: AnimatedAlign(
                  alignment: AlignmentDirectional(alignX, 0),
                  duration: duration,
                  curve: IrisMotion.springCurve,
                  child: FractionallySizedBox(
                    widthFactor: 1 / count,
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: scheme.irisSurface,
                        shape: IrisRadius.thumbShape(
                          side: BorderSide(
                            color: scheme.irisLineThumb,
                            width: 1,
                          ),
                        ),
                        shadows: IrisShadows.thumb(scheme.brightness),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (itemValue, itemLabel) in segments)
                    Expanded(
                      child: _SegmentCell(
                        label: itemLabel,
                        selected: itemValue == value,
                        onTap: () => onChanged(itemValue),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (this.height != null) return track;
    return LayoutBuilder(
      builder: (context, box) {
        final rtl = Directionality.of(context) == TextDirection.rtl;
        return GestureDetector(
          onHorizontalDragEnd: (details) {
            final fraction = details.localPosition.dx / box.maxWidth;
            final target = ((rtl ? 1 - fraction : fraction) * count)
                .floor()
                .clamp(0, count - 1);
            if (target != index) onChanged(segments[target].$1);
          },
          child: track,
        );
      },
    );
  }
}

class _SegmentCell extends StatefulWidget {
  const _SegmentCell({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_SegmentCell> createState() => _SegmentCellState();
}

class _SegmentCellState extends State<_SegmentCell> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      child: PressRegion(
        onTap: widget.onTap,
        onPressChange: (down) {
          if (mounted) setState(() => _pressed = down);
        },
        child: AnimatedScale(
          scale: _pressed && !context.disableAnimations ? 0.97 : 1.0,
          duration: context.motionDuration(IrisMotion.fast),
          curve: IrisMotion.springCurve,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  widget.label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style:
                      (widget.selected
                              ? IrisTypography.sm(
                                  context,
                                  emphasized: true,
                                  color: scheme.irisInk1,
                                )
                              : IrisTypography.smMedium(
                                  context,
                                  color: scheme.irisInk2,
                                ))
                          .toTabular,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class IrisListRow extends StatefulWidget {
  const IrisListRow({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailingValue,
    this.accentValue = false,
    this.showChevron = false,
    this.trailing,
    this.onTap,
    this.selected = false,
  });

  final Widget? leading;
  final Widget title;
  final Widget? subtitle;
  final String? trailingValue;
  final bool accentValue;
  final bool showChevron;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool selected;

  @override
  State<IrisListRow> createState() => _IrisListRowState();
}

class _IrisListRowState extends State<IrisListRow> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final interactive = widget.onTap != null;
    final bg = _pressed
        ? scheme.irisSurfaceActive
        : _hovered
        ? scheme.irisSurfaceHover
        : scheme.irisSurface.withAlpha(0);
    final end = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        if (widget.trailingValue case final value?)
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  (widget.accentValue
                          ? IrisTypography.sm(
                              context,
                              emphasized: true,
                              color: scheme.irisInk1,
                            )
                          : IrisTypography.smMedium(
                              context,
                              color: scheme.irisInk3,
                            ))
                      .toTabular,
            ),
          ),
        ?widget.trailing,
        if (widget.showChevron)
          GlyphIcon(
            AppGlyphs.chevronForward,
            size: 16,
            color: scheme.irisInk3.withValues(alpha: 0.72),
          ),
      ],
    );
    final desktop = MediaQuery.sizeOf(context).width > 600;
    final row = AnimatedContainer(
      duration: context.motionDuration(const Duration(milliseconds: 120)),
      curve: IrisMotion.springCurve,
      color: bg,
      constraints: BoxConstraints(
        minHeight: desktop ? 50 : IrisSpace.rowMinHeight,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: IrisSpace.rowX,
        vertical: desktop ? 11 : IrisSpace.rowY,
      ),
      child: Row(
        spacing: IrisSpace.iconGap,
        children: [
          if (widget.leading case final leading?)
            AnimatedScale(
              scale: interactive && _pressed && !context.disableAnimations
                  ? 0.94
                  : 1.0,
              duration: context.motionDuration(IrisMotion.fast),
              curve: IrisMotion.springCurve,
              child: leading,
            ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                DefaultTextStyle.merge(
                  style: IrisTypography.md(context),
                  child: widget.title,
                ),
                if (widget.subtitle case final subtitle?)
                  DefaultTextStyle.merge(
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: IrisTypography.sm(
                      context,
                      color: scheme.irisInk3,
                    ).toTabular,
                    child: subtitle,
                  ),
              ],
            ),
          ),
          if (widget.trailingValue != null ||
              widget.trailing != null ||
              widget.showChevron)
            widget.trailingValue == null
                ? end
                : Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: end,
                    ),
                  ),
        ],
      ),
    );
    if (!interactive) return row;
    return Semantics(
      button: true,
      selected: widget.selected,
      child: PressRegion(
        onTap: widget.onTap,
        onHover: (v) {
          if (mounted) setState(() => _hovered = v);
        },
        onPressChange: (v) {
          if (mounted) setState(() => _pressed = v);
        },
        child: row,
      ),
    );
  }
}

class IrisPageFooter extends StatelessWidget {
  const IrisPageFooter({
    super.key,
    required this.leading,
    required this.trailing,
  });

  final String leading;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    final style = IrisTypography.sm(
      context,
      color: context.colorScheme.irisInk3,
    ).toTabular;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        IrisSpace.pageX + 4,
        IrisSpace.sectionTop,
        IrisSpace.pageX + 4,
        0,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: 12,
        children: [
          Flexible(
            child: Text(
              leading,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          Text(trailing, maxLines: 1, softWrap: false, style: style),
        ],
      ),
    );
  }
}
