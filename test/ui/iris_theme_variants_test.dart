import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final brightness in Brightness.values) {
    test('Iris surface, status and selection tokens in $brightness', () {
      final dark = brightness == Brightness.dark;
      Color tone(int light, int night) => Color(dark ? night : light);
      final base = seededColorScheme(
        seedColor: const Color(0xFF03A9F4),
        brightness: brightness,
      );
      final scheme = irisScheme(base);
      expect(scheme.brightness, brightness);
      expect(scheme.shadow, base.shadow);
      expect(scheme.surface, tone(0xFFF8F7F5, 0xFF141414));
      expect(scheme.irisCanvas, scheme.surface);
      expect(scheme.irisWell, tone(0xFFEDECE9, 0xFF101010));
      expect(scheme.surfaceContainerHighest, scheme.irisWell);
      expect(scheme.irisSheetModal, tone(0xFFFFFFFF, 0xFF242424));
      expect(scheme.primary, tone(0xFF3A5A4A, 0xFF7FA790));
      expect(scheme.irisSelectedFg, tone(0xFFF7FAF8, 0xFF0F1713));
      expect(scheme.irisSurfaceHover, tone(0xFFF3F2F0, 0xFF272727));
      expect(scheme.irisSurfaceActive, tone(0xFFEAE9E6, 0xFF323232));
      expect(
        scheme.irisDockBg,
        tone(0xFFFDFCFB, 0xFF202020).withValues(alpha: 0.84),
      );
      expect(
        scheme.irisHeaderScrolled,
        tone(0xFFF8F7F5, 0xFF141414).withValues(alpha: 0.84),
      );
      expect(
        scheme.irisAccentTint,
        dark ? scheme.primary.withValues(alpha: 0.16) : const Color(0xFFE5EEE8),
      );
      expect(
        scheme.irisAccent2Tint,
        dark
            ? scheme.secondary.withValues(alpha: 0.16)
            : const Color(0xFFE7EEF0),
      );
      expect(
        scheme.irisWarnTint,
        dark
            ? const Color(0xFFC98B6B).withValues(alpha: 0.15)
            : const Color(0xFFF5EAE4),
      );
      expect(
        scheme.irisDangerTint,
        dark ? scheme.error.withValues(alpha: 0.16) : const Color(0xFFF6E6E6),
      );
      final line = tone(0xFF202020, 0xFFEEEEEE);
      expect(scheme.irisLineDock, line.withValues(alpha: dark ? 0.11 : 0.10));
      expect(scheme.irisLineThumb, line.withValues(alpha: dark ? 0.10 : 0.07));
      expect(scheme.irisDotInk, line.withValues(alpha: dark ? 0.07 : 0.075));
      expect(scheme.irisSlate, scheme.secondary);
      expect(scheme.irisSelectedBg, scheme.primary);
    });
  }
}
