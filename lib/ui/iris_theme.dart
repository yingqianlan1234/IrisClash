import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

extension IrisIconColor on ColorScheme {
  bool get _isDark => brightness == Brightness.dark;

  Color get warningIcon => irisWarn;

  Color get irisCanvas =>
      _isDark ? const Color(0xFF101513) : const Color(0xFFF6F7F4);

  Color get irisSurface =>
      _isDark ? const Color(0xFF171F1B) : const Color(0xFFFFFFFF);

  Color get irisSurfaceHover =>
      _isDark ? const Color(0xFF1D2722) : const Color(0xFFF2F5F1);

  Color get irisSurfaceActive =>
      _isDark ? const Color(0xFF222E28) : const Color(0xFFEAF0EB);

  Color get irisWell =>
      _isDark ? const Color(0xFF0C110E) : const Color(0xFFEAEFE9);

  Color get irisSheetModal =>
      _isDark ? const Color(0xFF19221E) : const Color(0xFFFFFFFF);

  Color get irisDockBg => _isDark
      ? const Color(0xFF171F1B).withValues(alpha: 0.84)
      : const Color(0xFFFCFDFB).withValues(alpha: 0.84);

  Color get irisHeaderScrolled => _isDark
      ? const Color(0xFF101513).withValues(alpha: 0.84)
      : const Color(0xFFF6F7F4).withValues(alpha: 0.84);

  Color get irisInk1 =>
      _isDark ? const Color(0xFFECF2EE) : const Color(0xFF18201C);

  Color get irisInk2 =>
      _isDark ? const Color(0xFFA6B6AD) : const Color(0xFF4A5750);

  Color get irisInk3 =>
      _isDark ? const Color(0xFF83948A) : const Color(0xFF64726A);

  Color get irisOnAccent =>
      _isDark ? const Color(0xFF0F1713) : const Color(0xFFF7FAF8);

  Color get irisAccent =>
      _isDark ? const Color(0xFF7FA790) : const Color(0xFF3A5A4A);

  Color get irisAccentTint => _isDark
      ? const Color(0xFF7FA790).withValues(alpha: 0.16)
      : const Color(0xFFE5EEE8);

  Color get irisAccent2 =>
      _isDark ? const Color(0xFF82A0A8) : const Color(0xFF4B6268);

  Color get irisAccent2Tint => _isDark
      ? const Color(0xFF82A0A8).withValues(alpha: 0.16)
      : const Color(0xFFE7EEF0);

  Color get irisWarn =>
      _isDark ? const Color(0xFFC98B6B) : const Color(0xFF94563A);

  Color get irisWarnTint => _isDark
      ? const Color(0xFFC98B6B).withValues(alpha: 0.15)
      : const Color(0xFFF5EAE4);

  Color get irisDanger =>
      _isDark ? const Color(0xFFD46C6C) : const Color(0xFFA63C3C);

  Color get irisDangerTint => _isDark
      ? const Color(0xFFD46C6C).withValues(alpha: 0.16)
      : const Color(0xFFF6E6E6);

  Color get irisLineSurface => _isDark
      ? const Color(0xFFE2F0E8).withValues(alpha: 0.085)
      : const Color(0xFF18201C).withValues(alpha: 0.085);

  Color get irisLineHairline => _isDark
      ? const Color(0xFFE2F0E8).withValues(alpha: 0.07)
      : const Color(0xFF18201C).withValues(alpha: 0.075);

  Color get irisLineDock => _isDark
      ? const Color(0xFFE2F0E8).withValues(alpha: 0.11)
      : const Color(0xFF18201C).withValues(alpha: 0.10);

  Color get irisLineThumb => _isDark
      ? const Color(0xFFE2F0E8).withValues(alpha: 0.10)
      : const Color(0xFF18201C).withValues(alpha: 0.07);

  Color get irisHairline => irisLineSurface;

  Color get irisSubtleHairline => irisLineHairline;

  Color get irisDotInk => irisLineHairline;

  Color get irisSlate => irisAccent2;

  Color get irisSelectedBg => primary;

  Color get irisSelectedFg => onPrimary;

  Color get irisSelectedSecondaryFg =>
      _isDark ? const Color(0xFF14221B) : const Color(0xFFDCE6E0);

  Color get irisSelectedWarningFg =>
      _isDark ? const Color(0xFF261209) : const Color(0xFFFFD6BF);

  Color get irisSelectedErrorFg =>
      _isDark ? const Color(0xFF2A0B0B) : const Color(0xFFFFD0CE);
}

ColorScheme irisScheme(ColorScheme base) {
  final dark = base.brightness == Brightness.dark;
  final canvas = Color(dark ? 0xFF101513 : 0xFFF6F7F4);
  final surface = Color(dark ? 0xFF171F1B : 0xFFFFFFFF);
  final well = Color(dark ? 0xFF0C110E : 0xFFEAEFE9);
  final raised = Color(dark ? 0xFF1E2823 : 0xFFE2E9E1);
  final low = Color(dark ? 0xFF141A17 : 0xFFF2F5F1);
  final ink1 = Color(dark ? 0xFFECF2EE : 0xFF18201C);
  final ink2 = Color(dark ? 0xFFA6B6AD : 0xFF4A5750);
  final ink3 = Color(dark ? 0xFF83948A : 0xFF64726A);
  final accent = Color(dark ? 0xFF7FA790 : 0xFF3A5A4A);
  final onAccent = Color(dark ? 0xFF0F1713 : 0xFFF7FAF8);
  final accentTint = dark
      ? const Color(0xFF1F3027)
      : const Color(0xFFE5EEE8);
  final accent2 = Color(dark ? 0xFF82A0A8 : 0xFF4B6268);
  final accent2Tint = dark
      ? const Color(0xFF1F2D31)
      : const Color(0xFFE7EEF0);
  final warn = Color(dark ? 0xFFC98B6B : 0xFF94563A);
  final danger = Color(dark ? 0xFFD46C6C : 0xFFA63C3C);
  final dangerTint = dark
      ? const Color(0xFF331D1D)
      : const Color(0xFFF6E6E6);
  final outline = Color(dark ? 0xFF56665D : 0xFF8B9991);
  final outlineVariant = Color(dark ? 0xFF27332C : 0xFFD7DFD9);
  return ColorScheme(
    brightness: base.brightness,
    primary: accent,
    onPrimary: onAccent,
    primaryContainer: accentTint,
    onPrimaryContainer: dark ? accent : ink1,
    primaryFixed: surface,
    secondary: accent2,
    secondaryContainer: accent2Tint,
    onSecondaryContainer: dark ? accent2 : ink1,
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
    surfaceContainerHighest: well,
    onSurfaceVariant: ink2,
    outline: outline,
    outlineVariant: outlineVariant,
    shadow: base.shadow,
    scrim: dark ? const Color(0x8F040806) : const Color(0x57121A16),
    inverseSurface: ink1,
    onInverseSurface: canvas,
    inversePrimary: onAccent,
    glyphFills: GlyphFills(
      (tone) => switch (tone) {
        GlyphTone.connection => (accentTint, accent),
        GlyphTone.data => (accent2Tint, accent2),
        GlyphTone.settings => (well, ink2),
        GlyphTone.system => (well, ink2),
      },
    ),
    statusFills: StatusFills(
      success: accent,
      onSuccess: onAccent,
      warning: warn,
      onWarning: onAccent,
      error: danger,
      onError: onAccent,
    ),
  ).toPureBlack(base.surface == Colors.black);
}
