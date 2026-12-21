import 'package:material_ui/material_ui.dart';

import 'motion/page_transitions.dart';

/// The civil defence colours from the Figma styles "Skyddsrum/Blå" and
/// "Skyddsrum/Orange" (the international civil defence sign).
const shelterBlue = Color(0xFF1D4E9E);
const shelterOrange = Color(0xFFF39200);

/// The gap between two buttons, stacked or side by side, in dp. Use it for
/// `SizedBox`es between buttons, `Wrap(spacing:, runSpacing:)` and dialog
/// actions. The theme's buttons are 48 dp tall with no extra tap padding, so
/// without a gap their outlines touch.
const double buttonSpacing = 12;

ThemeData buildShelterTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: shelterBlue,
    primary: shelterBlue,
  );
  return ThemeData(
    colorScheme: scheme,
    // Every MaterialPageRoute: a calm fade forwards, instant with reduced
    // motion, with Android's predictive back.
    pageTransitionsTheme: shelterPageTransitionsTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        side: BorderSide(color: scheme.primary, width: 2),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      // Validation errors must be readable in full, also with large text.
      errorMaxLines: 4,
      hintMaxLines: 2,
    ),
  );
}
