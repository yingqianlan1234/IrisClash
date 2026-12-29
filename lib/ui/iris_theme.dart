import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

extension IrisIconColor on ColorScheme {
  bool get _isDark => brightness == Brightness.dark;

  Color get warningIcon => irisWarn;

  Color get irisCanvas => surface == Colors.black
      ? surface
      : _isDark
      ? const Color(0xFF111111)
      : const Color(0xFFF5F5F5);

  Color get irisSurface =>
      _isDark ? const Color(0xFF1C1C1C) : const Color(0xFFFFFFFF);

  Color get irisSurfaceHover =>
      _isDark ? const Color(0xFF242424) : const Color(0xFFF0F0F0);

  Color get irisSurfaceActive =>
      _isDark ? const Color(0xFF2E2E2E) : const Color(0xFFE6E6E6);

  Color get irisWell =>
      _isDark ? const Color(0xFF141414) : const Color(0xFFEBEBEB);

  Color get irisSheetModal =>
      _isDark ? const Color(0xFF222222) : const Color(0xFFFFFFFF);

  Color get irisDockBg =>
      _isDark ? const Color(0xDB1E1E1E) : const Color(0xDBFFFFFF);

  Color get irisHeaderScrolled =>
      _isDark ? const Color(0xF0111111) : const Color(0xF0F5F5F5);

  Color get irisInk1 =>
      _isDark ? const Color(0xFFF2F2F2) : const Color(0xFF171717);

  Color get irisInk2 =>
      _isDark ? const Color(0xFFA8A8A8) : const Color(0xFF525252);

  Color get irisInk3 =>
      _isDark ? const Color(0xFF8A8A8A) : const Color(0xFF737373);

  Color get irisOnAccent =>
      _isDark ? const Color(0xFF111111) : const Color(0xFFFFFFFF);

  Color get irisAccent =>
      _isDark ? const Color(0xFFF2F2F2) : const Color(0xFF171717);

  Color get irisAccentTint =>
      _isDark ? const Color(0xFF2A2A2A) : const Color(0xFFEAEAEA);

  Color get irisAccent2 =>
      _isDark ? const Color(0xFFA3A3A3) : const Color(0xFF525252);

  Color get irisAccent2Tint =>
      _isDark ? const Color(0xFF252525) : const Color(0xFFEFEFEF);

  Color get irisSignal =>
      _isDark ? const Color(0xFF609BFF) : const Color(0xFF2563EB);
  Color get irisSignalTint =>
      _isDark ? const Color(0x24609BFF) : const Color(0x1A2563EB);
  Color get irisStatusOk =>
      _isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D);
  Color get irisWarn =>
      _isDark ? const Color(0xFFF59E0B) : const Color(0xFFB45309);

  Color get irisWarnTint =>
      _isDark ? const Color(0x24F59E0B) : const Color(0x1AB45309);

  Color get irisDanger =>
      _isDark ? const Color(0xFFF87171) : const Color(0xFFC81E1E);

  Color get irisDangerTint =>
      _isDark ? const Color(0x24F87171) : const Color(0x1AC81E1E);

  Color get irisLineSurface =>
      _isDark ? const Color(0x17FFFFFF) : const Color(0x14000000);

  Color get irisLineHairline =>
      _isDark ? const Color(0x11FFFFFF) : const Color(0x0F000000);

  Color get irisLineDock =>
      _isDark ? const Color(0x1FFFFFFF) : const Color(0x1A000000);

  Color get irisLineThumb =>
      _isDark ? const Color(0x1AFFFFFF) : const Color(0x12000000);

  Color get irisHairline => irisLineSurface;

  Color get irisSubtleHairline => irisLineHairline;

  Color get irisDotInk => irisLineHairline;

  Color get irisSlate => irisAccent2;

  Color get irisSelectedBg => primary;

  Color get irisSelectedFg => onPrimary;

  Color get irisSelectedSecondaryFg =>
      _isDark ? const Color(0xFF4A4A4A) : const Color(0xFFC4C4C4);

  Color get irisSelectedWarningFg =>
      _isDark ? const Color(0xFF92400E) : const Color(0xFFFDE68A);

  Color get irisSelectedErrorFg =>
      _isDark ? const Color(0xFF991B1B) : const Color(0xFFFECACA);
}

ColorScheme irisScheme(ColorScheme base) {
  final dark = base.brightness == Brightness.dark;
  final canvas = base.irisCanvas;
  final surface = base.irisSurface;
  final well = base.irisWell;
  final raised = Color(dark ? 0xFF282828 : 0xFFEBEBEB);
  final low = Color(dark ? 0xFF161616 : 0xFFF0F0F0);
  final ink1 = base.irisInk1;
  final ink2 = base.irisInk2;
  final ink3 = base.irisInk3;
  final accent = base.irisAccent;
  final onAccent = base.irisOnAccent;
  final accentTint = base.irisAccentTint;
  final accent2 = base.irisAccent2;
  final accent2Tint = base.irisAccent2Tint;
  final warn = base.irisWarn;
  final danger = base.irisDanger;
  final dangerTint = Color(dark ? 0xFF361919 : 0xFFFDF0F0);
  final outline = Color(dark ? 0xFF666666 : 0xFF999999);
  final outlineVariant = Color(dark ? 0xFF2E2E2E : 0xFFE0E0E0);
  return ColorScheme(
    brightness: base.brightness,
    primary: accent,
    onPrimary: onAccent,
    primaryContainer: accentTint,
    onPrimaryContainer: ink1,
    primaryFixed: surface,
    secondary: accent2,
    secondaryContainer: accent2Tint,
    onSecondaryContainer: ink1,
    tertiary: ink3,
    tertiaryContainer: well,
    onTertiaryContainer: ink1,
    error: danger,
    onError: onAccent,
    errorContainer: dangerTint,
    onErrorContainer: danger,
    surface: canvas,
    onSurface: ink1,
    surfaceBright: dark ? raised : surface,
    surfaceContainerLowest: dark ? well : surface,
    surfaceContainerLow: low,
    surfaceContainer: dark ? surface : canvas,
    surfaceContainerHigh: dark ? raised : well,
    surfaceContainerHighest: dark ? const Color(0xFF303030) : well,
    onSurfaceVariant: ink2,
    outline: outline,
    outlineVariant: outlineVariant,
    shadow: base.shadow,
    scrim: dark ? const Color(0x8F000000) : const Color(0x52000000),
    inverseSurface: ink1,
    onInverseSurface: canvas,
    inversePrimary: onAccent,
    glyphFills: GlyphFills(
      (_) => (dark ? const Color(0xFF262626) : well, ink2),
    ),
    statusFills: StatusFills(
      success: base.irisStatusOk,
      onSuccess: dark ? const Color(0xFF0A1F12) : onAccent,
      warning: warn,
      onWarning: dark ? const Color(0xFF1F1304) : onAccent,
      error: danger,
      onError: dark ? const Color(0xFF240A0A) : onAccent,
    ),
  ).toPureBlack(base.surface == Colors.black);
}
