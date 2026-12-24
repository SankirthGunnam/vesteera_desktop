import 'package:material_ui/material_ui.dart';

/// Brand palette carried over from the Vesteera mobile app
/// (`apps/mobile/src/theme/vesteera-theme.ts`).
abstract final class VesteeraPalette {
  static const primary = Color(0xFF0057A8);
  static const primaryLight = Color(0xFF2563EB);
  static const primaryDark = Color(0xFF003D7A);
  static const accent = Color(0xFFF7C948);
  static const accentDark = Color(0xFFF9A825);
  static const background = Color(0xFFF9FAFB);
  static const surface = Color(0xFFFFFFFF);
  static const border = Color(0xFFE5E7EB);
  static const textPrimary = Color(0xFF111827);
  static const textSecondary = Color(0xFF4B5563);
  static const textTertiary = Color(0xFF9CA3AF);
  static const success = Color(0xFF16A34A);
  static const warning = Color(0xFFFACC15);
  static const error = Color(0xFFDC2626);
  static const info = Color(0xFF3B82F6);
}

/// Dark surface tokens for the desktop studio.
abstract final class VesteeraDarkPalette {
  static const background = Color(0xFF0F1319);
  static const surface = Color(0xFF171C24);
  static const raised = Color(0xFF1F262F);
  static const border = Color(0xFF2A323C);
  static const textPrimary = Color(0xFFF3F4F6);
  static const textSecondary = Color(0xFFA1A1AA);
}

/// Colours for the drafting sheet.
///
/// These intentionally mirror the layer colours written by the SVG and DXF
/// exporters in `vesteera_core`, so what is drawn on screen matches what is
/// cut on paper.
abstract final class PatternLayerColors {
  static const stitch = Color(0xFF1565C0);
  static const allowance = Color(0xFFD32F2F);
  static const notch = Color(0xFF212121);
  static const grain = Color(0xFF424242);
  static const fold = Color(0xFFAA00AA);
  static const text = Color(0xFF212121);

  /// Paper tint behind the drafted sheet.
  static const sheet = Color(0xFFFFFFFF);
}

/// 8-point spacing scale, matching the mobile theme.
abstract final class Space {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
}

/// Corner radii from the mobile theme.
abstract final class Corners {
  static const sm = 6.0;
  static const md = 12.0;
  static const lg = 20.0;
  static const pill = 999.0;
}

/// Build the studio theme for [brightness].
ThemeData buildVesteeraTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: VesteeraPalette.primary,
    brightness: brightness,
  );

  final background = isDark ? VesteeraDarkPalette.background : VesteeraPalette.background;
  final surface = isDark ? VesteeraDarkPalette.surface : VesteeraPalette.surface;
  final border = isDark ? VesteeraDarkPalette.border : VesteeraPalette.border;
  final textPrimary = isDark ? VesteeraDarkPalette.textPrimary : VesteeraPalette.textPrimary;
  final textSecondary = isDark ? VesteeraDarkPalette.textSecondary : VesteeraPalette.textSecondary;

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme.copyWith(
      primary: VesteeraPalette.primary,
      secondary: VesteeraPalette.accent,
      surface: surface,
      error: VesteeraPalette.error,
    ),
    scaffoldBackgroundColor: background,
    dividerColor: border,
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: textPrimary,
      displayColor: textPrimary,
    ),
    dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corners.md),
        side: BorderSide(color: border),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 400),
      textStyle: TextStyle(color: textPrimary, fontSize: 12),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: surface,
      foregroundColor: textPrimary,
      elevation: 0,
      centerTitle: false,
      shape: Border(bottom: BorderSide(color: border)),
    ),
    extensions: <ThemeExtension<dynamic>>[
      StudioColors(
        background: background,
        surface: surface,
        raised: isDark ? VesteeraDarkPalette.raised : VesteeraPalette.background,
        border: border,
        textPrimary: textPrimary,
        textSecondary: textSecondary,
        accent: VesteeraPalette.accent,
      ),
    ],
  );
}

/// Studio-specific colours that Material's [ColorScheme] does not carry.
@immutable
class StudioColors extends ThemeExtension<StudioColors> {
  const StudioColors({
    required this.background,
    required this.surface,
    required this.raised,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
  });

  final Color background;
  final Color surface;
  final Color raised;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color accent;

  static StudioColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<StudioColors>() ?? const StudioColors(
      background: VesteeraPalette.background,
      surface: VesteeraPalette.surface,
      raised: VesteeraPalette.background,
      border: VesteeraPalette.border,
      textPrimary: VesteeraPalette.textPrimary,
      textSecondary: VesteeraPalette.textSecondary,
      accent: VesteeraPalette.accent,
    );
  }

  @override
  StudioColors copyWith({
    Color? background,
    Color? surface,
    Color? raised,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? accent,
  }) {
    return StudioColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      raised: raised ?? this.raised,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      accent: accent ?? this.accent,
    );
  }

  @override
  StudioColors lerp(ThemeExtension<StudioColors>? other, double t) {
    if (other is! StudioColors) {
      return this;
    }
    return StudioColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      raised: Color.lerp(raised, other.raised, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
    );
  }
}