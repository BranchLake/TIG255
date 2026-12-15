import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

export 'tokens.dart';

/// The app's light and dark themes. Screens take every color, text style
/// and shape from here; they don't hard-code their own.
abstract final class ShelterTheme {
  static final ThemeData light = _build(_lightScheme, ShelterColors.light);
  static final ThemeData dark = _build(_darkScheme, ShelterColors.dark);

  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: ShelterPalette.blue,
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFDCE6F7),
    onPrimaryContainer: Color(0xFF0B2A5C),
    secondary: ShelterPalette.inkMuted,
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFE1E5EA),
    onSecondaryContainer: ShelterPalette.ink,
    // Violet: AI-generated content.
    tertiary: Color(0xFF5B4B8A),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFECE7F7),
    onTertiaryContainer: Color(0xFF2A1F52),
    error: Color(0xFFB3261E),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFF9DEDC),
    onErrorContainer: Color(0xFF410E0B),
    surface: ShelterPalette.concrete,
    onSurface: ShelterPalette.ink,
    onSurfaceVariant: ShelterPalette.inkMuted,
    surfaceContainerLowest: ShelterPalette.paper,
    surfaceContainerLow: Color(0xFFF6F7F6),
    surfaceContainer: Color(0xFFE9ECEB),
    surfaceContainerHigh: Color(0xFFE3E6E6),
    surfaceContainerHighest: Color(0xFFDCE0E1),
    outline: ShelterPalette.rule,
    outlineVariant: ShelterPalette.ruleSoft,
    inverseSurface: Color(0xFF27313F),
    onInverseSurface: ShelterPalette.concrete,
    inversePrimary: ShelterPalette.nightBlue,
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    surfaceTint: Color(0x00000000),
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: ShelterPalette.nightBlue,
    onPrimary: Color(0xFF0B2A5C),
    primaryContainer: Color(0xFF1D3F78),
    onPrimaryContainer: Color(0xFFDCE6F7),
    secondary: Color(0xFFB9C3D0),
    onSecondary: Color(0xFF1E2733),
    secondaryContainer: Color(0xFF2C3644),
    onSecondaryContainer: Color(0xFFDCE2EA),
    tertiary: Color(0xFFCDBDFF),
    onTertiary: Color(0xFF2A1F52),
    tertiaryContainer: Color(0xFF3A2F63),
    onTertiaryContainer: Color(0xFFECE7F7),
    error: Color(0xFFFFB4AB),
    onError: Color(0xFF690005),
    errorContainer: Color(0xFF8C1D18),
    onErrorContainer: Color(0xFFFFDAD6),
    surface: ShelterPalette.night,
    onSurface: ShelterPalette.nightInk,
    onSurfaceVariant: ShelterPalette.nightInkMuted,
    surfaceContainerLowest: Color(0xFF0A0F15),
    surfaceContainerLow: Color(0xFF131A23),
    surfaceContainer: Color(0xFF18212C),
    surfaceContainerHigh: Color(0xFF1E2834),
    surfaceContainerHighest: Color(0xFF253040),
    outline: ShelterPalette.nightRule,
    outlineVariant: ShelterPalette.nightRuleSoft,
    inverseSurface: ShelterPalette.nightInk,
    onInverseSurface: Color(0xFF1E2733),
    inversePrimary: ShelterPalette.blue,
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    surfaceTint: Color(0x00000000),
  );

  /// The fill of a card: white paper on concrete by day, a raised slate
  /// in the dark.
  static Color cardColor(ColorScheme s) => s.brightness == Brightness.light
      ? s.surfaceContainerLowest
      : s.surfaceContainer;

  /// The fill of a panel set into a card.
  static Color insetColor(ColorScheme s) => s.brightness == Brightness.light
      ? s.surface
      : s.surfaceContainerHigh;

  /// Type scale: Roboto (the Android system face, works offline) set a
  /// step larger than Material's default for reading at arm's length in
  /// poor light. Headings are bold and slightly tight; body text has
  /// generous leading.
  static TextTheme _textTheme(Color ink) {
    TextStyle s(double size, double height, FontWeight w,
            [double spacing = 0]) =>
        TextStyle(
          fontFamily: 'Roboto',
          fontSize: size,
          height: height / size,
          fontWeight: w,
          letterSpacing: spacing,
          color: ink,
        );
    return TextTheme(
      displayLarge: s(48, 56, FontWeight.w700, -1),
      displayMedium: s(40, 48, FontWeight.w700, -0.8),
      displaySmall: s(34, 40, FontWeight.w700, -0.6),
      headlineLarge: s(30, 36, FontWeight.w700, -0.5),
      headlineMedium: s(27, 34, FontWeight.w700, -0.4),
      headlineSmall: s(24, 30, FontWeight.w700, -0.2),
      titleLarge: s(21, 28, FontWeight.w700, -0.1),
      titleMedium: s(17, 24, FontWeight.w600),
      titleSmall: s(15, 20, FontWeight.w600, 0.1),
      bodyLarge: s(17, 26, FontWeight.w400),
      bodyMedium: s(15, 22, FontWeight.w400),
      bodySmall: s(14, 20, FontWeight.w400),
      labelLarge: s(16, 20, FontWeight.w600, 0.1),
      labelMedium: s(14, 18, FontWeight.w600, 0.1),
      labelSmall: s(12, 16, FontWeight.w600, 0.2),
    );
  }

  static ThemeData _build(ColorScheme s, ShelterColors extra) {
    final text = _textTheme(s.onSurface);
    final card = cardColor(s);
    final light = s.brightness == Brightness.light;
    RoundedRectangleBorder rounded(double r, [BorderSide side = BorderSide.none]) =>
        RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(r), side: side);

    return ThemeData(
      useMaterial3: true,
      colorScheme: s,
      textTheme: text,
      scaffoldBackgroundColor: s.surface,
      canvasColor: s.surface,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      extensions: [extra],
      appBarTheme: AppBarTheme(
        backgroundColor: s.surface,
        foregroundColor: s.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
        systemOverlayStyle:
            light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      ),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: rounded(Radii.card, BorderSide(color: s.outlineVariant)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(Targets.primary),
          padding: const EdgeInsets.symmetric(horizontal: Space.xl),
          shape: rounded(Radii.control),
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(Targets.min + 4),
          padding: const EdgeInsets.symmetric(horizontal: Space.xl),
          foregroundColor: s.primary,
          backgroundColor: card,
          side: BorderSide(color: s.primary, width: 1.5),
          shape: rounded(Radii.control),
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size.fromHeight(Targets.min),
          padding: const EdgeInsets.symmetric(horizontal: Space.l),
          shape: rounded(Radii.control),
          textStyle: text.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size.square(Targets.min),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: card,
        side: BorderSide(color: s.outline),
        shape: rounded(Radii.chip),
        labelStyle: text.labelMedium?.copyWith(color: s.onSurface),
        iconTheme: IconThemeData(color: s.primary, size: 18),
        padding: const EdgeInsets.symmetric(horizontal: Space.xs),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: Space.l),
        minVerticalPadding: Space.m,
        minTileHeight: 56,
        iconColor: s.onSurfaceVariant,
        titleTextStyle: text.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
        subtitleTextStyle: text.bodyMedium?.copyWith(color: s.onSurfaceVariant),
        leadingAndTrailingTextStyle:
            text.bodyMedium?.copyWith(color: s.onSurfaceVariant),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 76,
        elevation: 0,
        backgroundColor: light ? s.surfaceContainerLowest : s.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        indicatorColor: s.primaryContainer,
        indicatorShape: rounded(Radii.control),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => text.labelMedium?.copyWith(
            color: states.contains(WidgetState.selected)
                ? s.onSurface
                : s.onSurfaceVariant,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 26,
            color: states.contains(WidgetState.selected)
                ? s.onPrimaryContainer
                : s.onSurfaceVariant,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: light ? s.surfaceContainerLowest : s.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: rounded(Radii.sheet),
        titleTextStyle: text.headlineSmall,
        contentTextStyle: text.bodyLarge,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: light ? s.surfaceContainerLowest : s.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.sheet)),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: s.primary,
        linearTrackColor: s.outlineVariant,
        circularTrackColor: Colors.transparent,
        linearMinHeight: 8,
        borderRadius: BorderRadius.circular(Radii.mark),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        contentPadding: const EdgeInsets.symmetric(
            horizontal: Space.l, vertical: Space.l),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.control),
          borderSide: BorderSide(color: s.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.control),
          borderSide: BorderSide(color: s.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.control),
          borderSide: BorderSide(color: s.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.control),
          borderSide: BorderSide(color: s.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.control),
          borderSide: BorderSide(color: s.error, width: 2),
        ),
        hintStyle: text.bodyLarge?.copyWith(color: s.onSurfaceVariant),
        labelStyle: text.bodyLarge?.copyWith(color: s.onSurfaceVariant),
        // Validation errors must be readable in full, also with large text.
        errorMaxLines: 4,
        hintMaxLines: 2,
      ),
      checkboxTheme: CheckboxThemeData(
        shape: rounded(5),
        side: BorderSide(color: s.onSurfaceVariant, width: 2),
        visualDensity: VisualDensity.standard,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, Targets.min)),
          textStyle: WidgetStatePropertyAll(text.labelLarge),
          side: WidgetStatePropertyAll(BorderSide(color: s.outline)),
          shape: WidgetStatePropertyAll(rounded(Radii.control)),
          backgroundColor: WidgetStateProperty.resolveWith((states) =>
              states.contains(WidgetState.selected) ? s.primary : card),
          foregroundColor: WidgetStateProperty.resolveWith((states) =>
              states.contains(WidgetState.selected) ? s.onPrimary : s.onSurface),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: s.inverseSurface,
        contentTextStyle: text.bodyMedium?.copyWith(color: s.onInverseSurface),
        actionTextColor: s.inversePrimary,
        shape: rounded(Radii.chip),
      ),
      dividerTheme: DividerThemeData(
        color: s.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      tooltipTheme: TooltipThemeData(
        textStyle: text.bodySmall?.copyWith(color: s.onInverseSurface),
        decoration: BoxDecoration(
          color: s.inverseSurface,
          borderRadius: BorderRadius.circular(Radii.chip),
        ),
      ),
    );
  }
}
