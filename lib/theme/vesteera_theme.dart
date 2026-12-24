import 'package:material_ui/material_ui.dart';

/// Brand palette carried over from the Vesteera mobile app
/// (`apps/mobile/src/theme/vesteera-theme.ts`).
abstract final class VesteeraPalette {
  static const primary = Color(0xFF0057A8);
  static const primaryLight = Color(0xFF2563EB);
  static const primaryDark = Color(0xFF003D7A);

  /// A lighter tint of [primary] for blue text, links, sliders and focus on
  /// dark surfaces. [primary] itself is only 2.5:1 as ink on the dark bench, so
  /// it is used as a fill with white text and never as text.
  static const primaryInk = Color(0xFF6AAEF5);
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

  /// Error red for the dark UI (7:1 on the surface). Always paired with an
  /// icon and words.
  static const errorOnDark = Color(0xFFFF7A70);
  static const info = Color(0xFF3B82F6);
}

/// Dark surface tokens for the desktop studio ("technical studio" direction).
abstract final class VesteeraDarkPalette {
  /// The bench around the sheet, and inset fields.
  static const background = Color(0xFF0C1015);
  static const surface = Color(0xFF131920);
  static const raised = Color(0xFF1B222B);

  /// Dividers. Decorative, so a low contrast is intended.
  static const border = Color(0xFF2B343F);

  /// Borders of inputs and steppers (3.2:1 on the surface).
  static const controlBorder = Color(0xFF5C6978);
  static const textPrimary = Color(0xFFE8ECF1);
  static const textSecondary = Color(0xFFA3AEBB);

  /// Units, rulers and echoes (5.5:1 on the surface).
  static const textTertiary = Color(0xFF8591A0);
  static const rulerTick = Color(0xFF7A8695);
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

  /// The sheet: a pale, cool film that keeps every layer colour legible.
  static const sheet = Color(0xFFF3F4F0);

  /// Grid lines on the sheet, kept thin so panels stay readable over them.
  static const gridMinor = Color(0xFFE1E5E0);
  static const gridMajor = Color(0xFFC5CCC6);

  /// The selected panel's bounding box and corner ticks on the sheet.
  static const selectionBox = Color(0xFF8A6200);

  /// Dimension lines and their numbers on the sheet.
  static const dimension = Color(0xFF3A4654);

  /// Snap guides on the sheet (proposed, not drawn yet).
  static const guide = Color(0xFF0B7A75);
}

/// 8-point spacing scale, matching the mobile theme.
abstract final class Space {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
}

/// Corner radii. Tight on purpose: the studio should read as an instrument.
abstract final class Corners {
  static const sm = 4.0;
  static const md = 6.0;
  static const lg = 8.0;
  static const pill = 999.0;
}

/// Type families and the numeric voice.
abstract final class StudioText {
  static const sans = 'IBMPlexSans';
  static const mono = 'IBMPlexMono';

  /// Every measurement is set in this: monospaced digits, tabular figures.
  static TextStyle num(
    double size, {
    FontWeight weight = FontWeight.w500,
    Color? color,
  }) => TextStyle(
    fontFamily: mono,
    fontSize: size,
    fontWeight: weight,
    color: color,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

/// Build the studio theme for [brightness].
ThemeData buildVesteeraTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: VesteeraPalette.primary,
    brightness: brightness,
  );

  final background = isDark
      ? VesteeraDarkPalette.background
      : VesteeraPalette.background;
  final surface = isDark
      ? VesteeraDarkPalette.surface
      : VesteeraPalette.surface;
  final raised = isDark
      ? VesteeraDarkPalette.raised
      : VesteeraPalette.background;
  final border = isDark ? VesteeraDarkPalette.border : VesteeraPalette.border;
  final controlBorder = isDark
      ? VesteeraDarkPalette.controlBorder
      : const Color(0xFF9CA3AF);
  final textPrimary = isDark
      ? VesteeraDarkPalette.textPrimary
      : VesteeraPalette.textPrimary;
  final textSecondary = isDark
      ? VesteeraDarkPalette.textSecondary
      : VesteeraPalette.textSecondary;
  final ink = isDark ? VesteeraPalette.primaryInk : VesteeraPalette.primary;
  final error = isDark ? VesteeraPalette.errorOnDark : VesteeraPalette.error;

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: StudioText.sans,
    colorScheme: scheme.copyWith(
      primary: VesteeraPalette.primary,
      // White on the brand blue is 7.2:1; the seed scheme's dark on-primary
      // left button labels hard to read.
      onPrimary: Colors.white,
      secondary: VesteeraPalette.accent,
      surface: surface,
      error: error,
    ),
    scaffoldBackgroundColor: background,
    dividerColor: border,
  );

  OutlineInputBorder outline(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(Corners.sm),
        borderSide: BorderSide(color: color, width: width),
      );

  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: StudioText.sans,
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
      decoration: BoxDecoration(
        color: raised,
        borderRadius: BorderRadius.circular(Corners.sm),
        border: Border.all(color: border),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: surface,
      foregroundColor: textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      shape: Border(bottom: BorderSide(color: border)),
    ),
    // Inputs are inset into the bench, with a control border that clears 3:1.
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: background,
      isDense: true,
      border: outline(controlBorder),
      enabledBorder: outline(controlBorder),
      focusedBorder: outline(ink, 2),
      errorBorder: outline(error),
      focusedErrorBorder: outline(error, 2),
      labelStyle: TextStyle(color: textSecondary),
      floatingLabelStyle: TextStyle(color: textSecondary),
      helperStyle: TextStyle(
        fontSize: 11.5,
        color: isDark
            ? VesteeraDarkPalette.textTertiary
            : VesteeraPalette.textTertiary,
      ),
      errorStyle: TextStyle(fontSize: 11.5, color: error),
      suffixStyle: StudioText.num(
        12.5,
        color: isDark
            ? VesteeraDarkPalette.textTertiary
            : VesteeraPalette.textTertiary,
      ),
    ),
    // Blue fill with white text; the brand blue is never used as ink on dark.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: VesteeraPalette.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 44),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Corners.sm),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: ink),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: ink,
      thumbColor: ink,
      inactiveTrackColor: border,
      overlayColor: ink.withValues(alpha: 0.14),
      valueIndicatorColor: raised,
      valueIndicatorTextStyle: StudioText.num(12, color: textPrimary),
    ),
    // Selected is yellow, drawn as an outline, never a tint of the whole chip.
    chipTheme: ChipThemeData(
      backgroundColor: Colors.transparent,
      selectedColor: raised,
      showCheckmark: true,
      checkmarkColor: VesteeraPalette.accent,
      labelStyle: TextStyle(color: textPrimary, fontSize: 13),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corners.sm),
      ),
      side: BorderSide(color: controlBorder),
    ),
    // One outline for the whole group. The selected segment is told apart by
    // a lighter fill and a yellow check, since yellow means "selected".
    segmentedButtonTheme: SegmentedButtonThemeData(
      selectedIcon: const Icon(
        Icons.check,
        size: 16,
        color: VesteeraPalette.accent,
      ),
      style: ButtonStyle(
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Corners.sm),
          ),
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? (isDark ? const Color(0xFF2A3441) : const Color(0xFFE5E7EB))
              : Colors.transparent,
        ),
        foregroundColor: WidgetStatePropertyAll(textPrimary),
        side: WidgetStatePropertyAll(BorderSide(color: controlBorder)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      width: 560,
      backgroundColor: raised,
      contentTextStyle: TextStyle(color: textPrimary, fontSize: 13),
      actionTextColor: ink,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corners.md),
        side: BorderSide(color: border),
      ),
    ),
    extensions: <ThemeExtension<dynamic>>[
      StudioColors(
        background: background,
        surface: surface,
        raised: raised,
        border: border,
        controlBorder: controlBorder,
        textPrimary: textPrimary,
        textSecondary: textSecondary,
        textTertiary: isDark
            ? VesteeraDarkPalette.textTertiary
            : VesteeraPalette.textTertiary,
        accent: VesteeraPalette.accent,
        primaryInk: ink,
        error: error,
        rulerTick: isDark
            ? VesteeraDarkPalette.rulerTick
            : const Color(0xFF6B7280),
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
    required this.controlBorder,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.accent,
    required this.primaryInk,
    required this.error,
    required this.rulerTick,
  });

  final Color background;
  final Color surface;
  final Color raised;
  final Color border;
  final Color controlBorder;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;

  /// The one colour that means "selected".
  final Color accent;

  /// Blue for text, links and focus on this surface.
  final Color primaryInk;
  final Color error;
  final Color rulerTick;

  static const StudioColors fallback = StudioColors(
    background: VesteeraPalette.background,
    surface: VesteeraPalette.surface,
    raised: VesteeraPalette.background,
    border: VesteeraPalette.border,
    controlBorder: Color(0xFF9CA3AF),
    textPrimary: VesteeraPalette.textPrimary,
    textSecondary: VesteeraPalette.textSecondary,
    textTertiary: VesteeraPalette.textTertiary,
    accent: VesteeraPalette.accent,
    primaryInk: VesteeraPalette.primary,
    error: VesteeraPalette.error,
    rulerTick: Color(0xFF6B7280),
  );

  static StudioColors of(BuildContext context) =>
      Theme.of(context).extension<StudioColors>() ?? fallback;

  @override
  StudioColors copyWith({
    Color? background,
    Color? surface,
    Color? raised,
    Color? border,
    Color? controlBorder,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? accent,
    Color? primaryInk,
    Color? error,
    Color? rulerTick,
  }) {
    return StudioColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      raised: raised ?? this.raised,
      border: border ?? this.border,
      controlBorder: controlBorder ?? this.controlBorder,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      accent: accent ?? this.accent,
      primaryInk: primaryInk ?? this.primaryInk,
      error: error ?? this.error,
      rulerTick: rulerTick ?? this.rulerTick,
    );
  }

  @override
  StudioColors lerp(ThemeExtension<StudioColors>? other, double t) {
    if (other is! StudioColors) {
      return this;
    }
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return StudioColors(
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      raised: mix(raised, other.raised),
      border: mix(border, other.border),
      controlBorder: mix(controlBorder, other.controlBorder),
      textPrimary: mix(textPrimary, other.textPrimary),
      textSecondary: mix(textSecondary, other.textSecondary),
      textTertiary: mix(textTertiary, other.textTertiary),
      accent: mix(accent, other.accent),
      primaryInk: mix(primaryInk, other.primaryInk),
      error: mix(error, other.error),
      rulerTick: mix(rulerTick, other.rulerTick),
    );
  }
}
