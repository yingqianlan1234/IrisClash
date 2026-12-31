import 'dart:ui' show ImageFilter;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'iris_theme.dart';

const irisTopNavHeight = 48.0;

class IrisTopNavDestination {
  const IrisTopNavDestination({
    required this.label,
    required this.glyph,
    this.badgeAlert = false,
  });

  final String label;
  final Glyph glyph;
  final bool badgeAlert;
}

class IrisTopNavScope extends InheritedWidget {
  const IrisTopNavScope({
    super.key,
    required this.provided,
    required super.child,
  });

  final bool provided;

  static bool isProvided(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<IrisTopNavScope>()?.provided ??
      false;

  @override
  bool updateShouldNotify(IrisTopNavScope oldWidget) =>
      provided != oldWidget.provided;
}

class IrisTopNavBrand extends StatelessWidget {
  const IrisTopNavBrand({
    super.key,
    required this.title,
    required this.running,
    required this.compact,
    this.onTap,
  });

  final String title;
  final bool running;
  final bool compact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: ShapeDecoration(
              color: running ? scheme.irisStatusOk : Colors.transparent,
              shape: AppShape.full.copyWith(
                side: BorderSide(
                  color: running ? scheme.irisStatusOk : scheme.irisInk3,
                  width: 1.5,
                ),
              ),
            ),
            child: const SizedBox.square(dimension: 8),
          ),
          if (!compact) ...[
            const SizedBox(width: 8),
            Text(
              title,
              maxLines: 1,
              softWrap: false,
              style: AppTextStyle.subheadline
                  .of(context, emphasized: true)
                  .copyWith(color: scheme.irisInk1, letterSpacing: -0.3),
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return content;
    return PressRegion(onTap: onTap, child: content);
  }
}

class IrisTopNavStrip extends StatelessWidget {
  const IrisTopNavStrip({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    this.compact = false,
  });

  final List<IrisTopNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool compact;

  KeyEventResult _handleArrowKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final direction = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft => TraversalDirection.left,
      LogicalKeyboardKey.arrowRight => TraversalDirection.right,
      _ => null,
    };
    if (direction == null) {
      return KeyEventResult.ignored;
    }
    final primary = FocusManager.instance.primaryFocus;
    if (primary != null && primary.focusInDirection(direction)) {
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    if (destinations.isEmpty) {
      return const SizedBox.shrink();
    }
    return FocusTraversalGroup(
      policy: WidgetOrderTraversalPolicy(),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: _handleArrowKey,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const ClampingScrollPhysics(),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, item) in destinations.indexed)
                _TopNavTab(
                  destination: item,
                  selected: index == selectedIndex,
                  compact: compact,
                  onTap: () => onSelected(index),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopNavTab extends StatefulWidget {
  const _TopNavTab({
    required this.destination,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  final IrisTopNavDestination destination;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  @override
  State<_TopNavTab> createState() => _TopNavTabState();
}

class _TopNavTabState extends State<_TopNavTab> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final fg = widget.selected
        ? scheme.irisInk1
        : _hovered
        ? scheme.irisInk1
        : scheme.irisInk2;
    final style = AppTextStyle.custom(
      context,
      size: 14,
      leading: 20,
      weight: widget.selected ? FontWeight.w600 : FontWeight.w500,
    ).copyWith(color: fg);
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.destination.label,
      child: PressRegion(
        onTap: widget.onTap,
        onHover: (value) => setState(() => _hovered = value),
        onFocusChange: (value) => setState(() => _focused = value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: widget.selected
                  ? scheme.irisSurfaceActive
                  : _hovered
                  ? scheme.onSurface.withValues(alpha: 0.05)
                  : Colors.transparent,
              shape: (widget.selected ? AppShape.full : AppShape.sm).copyWith(
                side: _focused ? focusRingSide(scheme) : BorderSide.none,
              ),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: widget.compact ? 10 : 14,
              ),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.destination.label,
                      maxLines: 1,
                      softWrap: false,
                      style: style,
                    ),
                    if (widget.destination.badgeAlert) ...[
                      const SizedBox(width: 5),
                      DecoratedBox(
                        decoration: ShapeDecoration(
                          color: scheme.error,
                          shape: AppShape.full,
                        ),
                        child: const SizedBox.square(dimension: 6),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _NavSlot { leading, drag, strip, trailing }

class IrisTopNavLayout extends StatelessWidget {
  const IrisTopNavLayout({
    super.key,
    this.leading,
    this.dragSurface,
    this.strip,
    this.trailing,
  });

  final Widget? leading;
  final Widget? dragSurface;
  final Widget? strip;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return CustomMultiChildLayout(
      delegate: _NavLayoutDelegate(),
      children: [
        if (leading != null) LayoutId(id: _NavSlot.leading, child: leading!),
        if (dragSurface != null)
          LayoutId(id: _NavSlot.drag, child: dragSurface!),
        if (strip != null) LayoutId(id: _NavSlot.strip, child: strip!),
        if (trailing != null) LayoutId(id: _NavSlot.trailing, child: trailing!),
      ],
    );
  }
}

class _NavLayoutDelegate extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    final side = BoxConstraints.tightFor(height: size.height);
    var left = 0.0;
    var right = size.width;
    if (hasChild(_NavSlot.leading)) {
      left = layoutChild(_NavSlot.leading, side).width;
      positionChild(_NavSlot.leading, Offset.zero);
    }
    if (hasChild(_NavSlot.trailing)) {
      right -= layoutChild(_NavSlot.trailing, side).width;
      positionChild(_NavSlot.trailing, Offset(right, 0));
    }
    final available = (right - left).clamp(0.0, size.width);
    if (hasChild(_NavSlot.drag)) {
      layoutChild(
        _NavSlot.drag,
        BoxConstraints.tightFor(width: available, height: size.height),
      );
      positionChild(_NavSlot.drag, Offset(left, 0));
    }
    if (hasChild(_NavSlot.strip)) {
      final strip = layoutChild(
        _NavSlot.strip,
        BoxConstraints.loose(Size(available, size.height)),
      );
      final offset = ((size.width - strip.width) / 2 - left).clamp(
        0.0,
        available - strip.width,
      );
      positionChild(
        _NavSlot.strip,
        Offset(left + offset, (size.height - strip.height) / 2),
      );
    }
  }

  @override
  bool shouldRelayout(_NavLayoutDelegate oldDelegate) => false;
}

class IrisTopNavBar extends StatelessWidget {
  const IrisTopNavBar({
    super.key,
    required this.brandTitle,
    required this.running,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    this.leadingInset = 0,
    this.trailing,
    this.backgroundColor,
    this.height = irisTopNavHeight,
  });

  final String brandTitle;
  final bool running;
  final List<IrisTopNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final double leadingInset;
  final Widget? trailing;
  final Color? backgroundColor;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Surface(
      color: backgroundColor ?? Colors.transparent,
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final compactNav = width < 820;
            final showBrand = width >= 600;
            final compactBrand = width < 760;
            return IrisTopNavLayout(
              leading: Padding(
                padding: EdgeInsets.only(left: leadingInset),
                child: showBrand
                    ? IrisTopNavBrand(
                        title: brandTitle,
                        running: running,
                        compact: compactBrand,
                        onTap: destinations.isEmpty
                            ? null
                            : () => onSelected(0),
                      )
                    : null,
              ),
              strip: IrisTopNavStrip(
                destinations: destinations,
                selectedIndex: selectedIndex,
                onSelected: onSelected,
                compact: compactNav,
              ),
              trailing: trailing,
            );
          },
        ),
      ),
    );
  }
}

class IrisHeaderOverlay extends StatefulWidget {
  const IrisHeaderOverlay({
    super.key,
    required this.child,
    this.header,
    this.enabled = true,
    this.height = irisTopNavHeight,
    this.opacity,
  });
  final Widget child;
  final Widget? header;
  final bool enabled;
  final double height;
  final double? opacity;
  @override
  State<IrisHeaderOverlay> createState() => _IrisHeaderOverlayState();
}

class _IrisHeaderOverlayState extends State<IrisHeaderOverlay> {
  final progress = IrisHeaderProgress();
  @override
  void dispose() {
    progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mobile = widget.header == null;
    final active =
        widget.enabled && (!mobile || MediaQuery.sizeOf(context).width <= 600);
    final top = active && !mobile ? widget.height : null;
    final bar = active && mobile
        ? MediaQuery.paddingOf(context).top + 48
        : widget.height;
    return Stack(
      children: [
        Positioned.fill(
          child: NotificationListener<ScrollNotification>(
            onNotification: progress.update,
            child: _HeaderTopPadding(top: top, child: widget.child),
          ),
        ),
        if (active)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: bar + (mobile ? 16 : 18),
            child: IrisHeaderVeil(
              bar: bar,
              mobile: mobile,
              opacity: widget.opacity,
              progress: progress,
            ),
          ),
        if (active && widget.header != null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: bar,
            child: widget.header!,
          ),
      ],
    );
  }
}

class _HeaderTopPadding extends StatelessWidget {
  const _HeaderTopPadding({required this.top, required this.child});

  final double? top;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final top = this.top;
    return MediaQuery(
      data: top == null
          ? media
          : media.copyWith(
              padding: media.padding.copyWith(top: top),
              viewPadding: media.viewPadding.copyWith(top: top),
            ),
      child: child,
    );
  }
}

class IrisHeaderProgress extends ValueNotifier<double> {
  IrisHeaderProgress() : super(0);
  bool update(ScrollNotification event) {
    final metrics = event.metrics;
    if (metrics.axis == Axis.vertical && event is ScrollUpdateNotification) {
      value = ((metrics.pixels - metrics.minScrollExtent) / 24).clamp(0.0, 1.0);
    }
    return false;
  }
}

class IrisHeaderVeil extends StatelessWidget {
  const IrisHeaderVeil({
    super.key,
    required this.bar,
    required this.mobile,
    this.opacity,
    required this.progress,
  });
  final double bar;
  final bool mobile;
  final double? opacity;
  final IrisHeaderProgress progress;
  @override
  Widget build(BuildContext context) {
    if (!mobile) {
      if (opacity != null) return const SizedBox.expand();
      return IgnorePointer(
        child: ColoredBox(
          color: SurfaceLevel.page.colorOf(context.colorScheme),
        ),
      );
    }
    final blur =
        LiquidGlassScope.of(context) &&
        !MediaQuery.disableAnimationsOf(context);
    final scheme = context.colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    return IgnorePointer(
      child: ValueListenableBuilder<double>(
        valueListenable: progress,
        builder: (context, t, _) {
          double mix(double a, double b) => a + (b - a) * t;
          Widget band(double height, double sigma) => SizedBox(
            height: height,
            width: double.infinity,
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: sigma,
                  sigmaY: sigma,
                  tileMode: TileMode.clamp,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          );
          final alpha = !blur
              ? [.98, .88, .45]
              : [
                  mix(.86, .96),
                  mix(.64, dark ? .82 : .84),
                  mix(.24, dark ? .36 : .40),
                ];
          return Stack(
            fit: StackFit.expand,
            children: [
              if (blur)
                Column(
                  children: [
                    band(bar, mix(10, 16)),
                    band(9, mix(4, 7)),
                    band(7, mix(1.5, 2.5)),
                  ],
                ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, .62, .82, 1],
                    colors: [
                      for (final a in [
                        alpha.first * (opacity ?? 1),
                        alpha[1],
                        alpha[2],
                        0.0,
                      ])
                        scheme.irisCanvas.withValues(alpha: a),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
