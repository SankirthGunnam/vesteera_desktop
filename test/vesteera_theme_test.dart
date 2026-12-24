import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/state/layer_visibility.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

void main() {
  group('buildVesteeraTheme', () {
    test('light theme uses the Vesteera background and primary', () {
      final theme = buildVesteeraTheme(Brightness.light);
      expect(theme.brightness, Brightness.light);
      expect(theme.scaffoldBackgroundColor, VesteeraPalette.background);
      expect(theme.colorScheme.primary, VesteeraPalette.primary);
      expect(theme.colorScheme.secondary, VesteeraPalette.accent);
    });

    test('dark theme uses the dark studio surfaces', () {
      final theme = buildVesteeraTheme(Brightness.dark);
      expect(theme.brightness, Brightness.dark);
      expect(theme.scaffoldBackgroundColor, VesteeraDarkPalette.background);
    });

    test('both brightnesses carry the studio colour extension', () {
      for (final brightness in Brightness.values) {
        final theme = buildVesteeraTheme(brightness);
        expect(theme.extension<StudioColors>(), isNotNull);
      }
    });
  });

  group('PatternLayerColors', () {
    test('match the layer colours written by the exporters', () {
      // Blue stitch line, red allowance, magenta fold: the cut-room convention.
      expect(PatternLayerColors.stitch, const Color(0xFF1565C0));
      expect(PatternLayerColors.allowance, const Color(0xFFD32F2F));
      expect(PatternLayerColors.fold, const Color(0xFFAA00AA));
    });
  });

  group('LayerVisibility', () {
    test('hides a layer and shows it again', () {
      const visibility = LayerVisibility.all;
      expect(visibility.isVisible(PatternLayer.notches), isTrue);

      final hidden = visibility.toggle(PatternLayer.notches);
      expect(hidden.isVisible(PatternLayer.notches), isFalse);
      expect(hidden.isVisible(PatternLayer.stitch), isTrue);

      expect(
        hidden.toggle(PatternLayer.notches).isVisible(PatternLayer.notches),
        isTrue,
      );
    });

    test('every production layer has a label', () {
      for (final layer in PatternLayer.values) {
        expect(layer.label, isNotEmpty);
      }
    });
  });
}
