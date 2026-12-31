import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import 'iris_theme.dart';

abstract final class IrisRadius {
  static const double sheet = 16.0;
  static const double track = 11.0;
  static const double thumb = 8.0;
  static const double icon = 9.0;
  static const double modal = 22.0;
  static const double pill = 999.0;

  static BorderRadius get sheetRadius => BorderRadius.circular(sheet);
  static BorderRadius get trackRadius => BorderRadius.circular(track);
  static BorderRadius get thumbRadius => BorderRadius.circular(thumb);
  static BorderRadius get iconRadius => BorderRadius.circular(icon);
  static BorderRadius get modalTopRadius =>
      const BorderRadius.vertical(top: Radius.circular(modal));

  static RoundedSuperellipseBorder sheetShape({BorderSide? side}) =>
      RoundedSuperellipseBorder(
        borderRadius: sheetRadius,
        side: side ?? BorderSide.none,
      );

  static RoundedSuperellipseBorder trackShape({BorderSide? side}) =>
      RoundedSuperellipseBorder(
        borderRadius: trackRadius,
        side: side ?? BorderSide.none,
      );

  static RoundedSuperellipseBorder thumbShape({BorderSide? side}) =>
      RoundedSuperellipseBorder(
        borderRadius: thumbRadius,
        side: side ?? BorderSide.none,
      );

  static RoundedSuperellipseBorder iconShape({BorderSide? side}) =>
      RoundedSuperellipseBorder(
        borderRadius: iconRadius,
        side: side ?? BorderSide.none,
      );

  static RoundedSuperellipseBorder modalTopShape({BorderSide? side}) =>
      RoundedSuperellipseBorder(
        borderRadius: modalTopRadius,
        side: side ?? BorderSide.none,
      );

  static ShapeBorder pillShape({BorderSide? side}) =>
      AppShape.full.copyWith(side: side ?? BorderSide.none);
}

abstract final class IrisSpace {
  static const double pageX = 16.0;
  static const double rowX = 16.0;
  static const double rowY = 13.0;
  static const double rowMinHeight = 54.0;
  static const double iconSlot = 28.0;
  static const double iconGap = 12.0;
  static const double dividerInset = 56.0;
  static const double sectionTop = 20.0;
  static const double sectionTopFirst = 8.0;
  static const double sectionBottom = 8.0;
  static const double stackedGap = 10.0;
  static const double segTrackHeight = 40.0;
  static const double segTrackPadding = 3.0;
  static const double dockHeight = 60.0;
  static const double dockBottom = 12.0;
  static const double dockBreathing = 28.0;
  static const double dockVeilExtra = 14.0;
  static const double dockClearanceBase =
      dockHeight + dockBottom + dockBreathing;
}

abstract final class IrisTypography {
  static TextStyle h1(BuildContext context, {Color? color}) =>
      AppTextStyle.custom(
        context,
        size: 26,
        leading: 31.2,
        weight: FontWeight.w600,
      ).copyWith(
        letterSpacing: -0.65,
        color: color ?? context.colorScheme.irisInk1,
      );

  static TextStyle lg(BuildContext context, {Color? color}) =>
      AppTextStyle.custom(
        context,
        size: 18,
        leading: 23.4,
        weight: FontWeight.w600,
      ).copyWith(
        letterSpacing: -0.27,
        color: color ?? context.colorScheme.irisInk1,
      );

  static TextStyle md(
    BuildContext context, {
    bool emphasized = false,
    Color? color,
  }) => AppTextStyle.custom(
    context,
    size: 15,
    leading: 20.25,
    weight: emphasized ? FontWeight.w600 : FontWeight.w500,
  ).copyWith(color: color ?? context.colorScheme.irisInk1);

  static TextStyle sm(
    BuildContext context, {
    bool emphasized = false,
    Color? color,
  }) => AppTextStyle.custom(
    context,
    size: 13,
    leading: 17.55,
    weight: emphasized ? FontWeight.w600 : FontWeight.w400,
  ).copyWith(color: color ?? context.colorScheme.irisInk3);

  static TextStyle smMedium(BuildContext context, {Color? color}) =>
      AppTextStyle.custom(
        context,
        size: 13,
        leading: 17.55,
        weight: FontWeight.w500,
      ).copyWith(color: color ?? context.colorScheme.irisInk2);
}

abstract final class IrisShadows {
  static List<BoxShadow> surface(Brightness brightness) =>
      brightness == Brightness.dark ? _surfaceDark : _surfaceLight;

  static List<BoxShadow> thumb(Brightness brightness) =>
      brightness == Brightness.dark ? _thumbDark : _thumbLight;

  static List<BoxShadow> dock(Brightness brightness) =>
      brightness == Brightness.dark ? _dockDark : _dockLight;

  static List<BoxShadow> modal(Brightness brightness) =>
      brightness == Brightness.dark ? _modalDark : _modalLight;

  static const _surfaceLight = [
    BoxShadow(color: Color(0x0A000000), offset: Offset(0, 1), blurRadius: 2),
    BoxShadow(
      color: Color(0x12000000),
      offset: Offset(0, 8),
      blurRadius: 18,
      spreadRadius: -12,
    ),
  ];

  static const _surfaceDark = [
    BoxShadow(
      color: Color(0x7A000000),
      offset: Offset(0, 8),
      blurRadius: 20,
      spreadRadius: -14,
    ),
  ];

  static const _thumbLight = [
    BoxShadow(color: Color(0x12000000), offset: Offset(0, 1), blurRadius: 2),
    BoxShadow(color: Color(0x0A000000), offset: Offset(0, 2), blurRadius: 5),
  ];

  static const _thumbDark = [
    BoxShadow(color: Color(0x66000000), offset: Offset(0, 1), blurRadius: 3),
  ];

  static const _dockLight = [
    BoxShadow(
      color: Color(0x1F000000),
      offset: Offset(0, 8),
      blurRadius: 24,
      spreadRadius: -8,
    ),
    BoxShadow(color: Color(0x0D000000), offset: Offset(0, 1), blurRadius: 2),
  ];

  static const _dockDark = [
    BoxShadow(
      color: Color(0x99000000),
      offset: Offset(0, 12),
      blurRadius: 28,
      spreadRadius: -8,
    ),
  ];

  static const _modalLight = [
    BoxShadow(color: Color(0x29000000), offset: Offset(0, -10), blurRadius: 32),
  ];

  static const _modalDark = [
    BoxShadow(color: Color(0x99000000), offset: Offset(0, -12), blurRadius: 36),
  ];
}

enum GlassDepth {
  status(26, .66, .51, 20, 46),
  exit(36, .76, .72, 26, 54),
  mode(16, .42, .42, 12, 28),
  telemetry(20, .70, .56, 16, 36),
  commands(40, .86, .78, 32, 80);

  const GlassDepth(this.sigma, this.dark, this.light, this.dy, this.blur);
  final double sigma, dark, light, dy, blur;
}

Color glassRim(bool dark) => Colors.white.withValues(alpha: dark ? .14 : .69);

final glassContactShadow = BoxShadow(
  offset: const Offset(0, 3),
  blurRadius: 7,
  color: Colors.black.withValues(alpha: .05),
);

class IrisPageGlass extends InheritedWidget {
  const IrisPageGlass({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<IrisPageGlass>() != null;

  @override
  bool updateShouldNotify(IrisPageGlass oldWidget) => false;

  static Color tint(
    BuildContext context,
    Color color, [
    GlassDepth depth = GlassDepth.telemetry,
  ]) => color.withValues(
    alpha: context.colorScheme.brightness == Brightness.dark
        ? depth.dark
        : depth.light,
  );

  static ShapeDecoration panel(
    BuildContext context,
    RoundedSuperellipseBorder shape, {
    Color? color,
  }) {
    final scheme = context.colorScheme;
    return ShapeDecoration(
      color: tint(context, color ?? scheme.irisSurface),
      shape: shape.copyWith(
        side: BorderSide(
          color: glassRim(scheme.brightness == Brightness.dark),
          strokeAlign: BorderSide.strokeAlignOutside,
        ),
      ),
      shadows: [glassContactShadow],
    );
  }
}
