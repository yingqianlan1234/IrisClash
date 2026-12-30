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
      expect(scheme.irisSignal, tone(0xFF171717, 0xFFF2F2F2));
      expect(scheme.irisSignalTint, tone(0x1A171717, 0x24F2F2F2));
      expect(scheme.shadow, base.shadow);
      expect(scheme.irisCanvas, scheme.surface);
      expect(scheme.surface, tone(0xFFF5F5F5, 0xFF111111));
      expect(scheme.irisWell, tone(0xFFEBEBEB, 0xFF141414));
      expect(scheme.surfaceContainerHighest, tone(0xFFEBEBEB, 0xFF303030));
      expect(scheme.irisSheetModal, tone(0xFFFFFFFF, 0xFF222222));
      expect(scheme.primary, tone(0xFF171717, 0xFFF2F2F2));
      expect(scheme.irisSelectedFg, tone(0xFFFFFFFF, 0xFF111111));
      expect(scheme.irisSurfaceHover, tone(0xFFF0F0F0, 0xFF242424));
      expect(scheme.irisSurfaceActive, tone(0xFFE6E6E6, 0xFF2E2E2E));
      expect(scheme.irisDockBg, tone(0xDBFFFFFF, 0xDB1E1E1E));
      expect(scheme.irisHeaderScrolled, tone(0xF0F5F5F5, 0xF0111111));
      expect(scheme.irisAccentTint, tone(0xFFEAEAEA, 0xFF2A2A2A));
      expect(scheme.irisAccent2Tint, tone(0xFFEFEFEF, 0xFF252525));
      expect(scheme.irisWarnTint, tone(0x1AB45309, 0x24F59E0B));
      expect(scheme.irisDangerTint, tone(0x1AC81E1E, 0x24F87171));
      expect(scheme.irisLineDock, tone(0x1A000000, 0x1FFFFFFF));
      expect(scheme.irisLineThumb, tone(0x12000000, 0x1AFFFFFF));
      expect(scheme.irisDotInk, tone(0x0F000000, 0x11FFFFFF));
      expect(scheme.irisSlate, scheme.secondary);
      expect(scheme.irisSelectedBg, scheme.primary);
    });
  }
}
