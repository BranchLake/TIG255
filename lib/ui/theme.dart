import 'package:material_ui/material_ui.dart';

/// The civil defence colours from the Figma styles "Skyddsrum/Blå" and
/// "Skyddsrum/Orange" (the international civil defence sign).
const shelterBlue = Color(0xFF1D4E9E);
const shelterOrange = Color(0xFFF39200);

/// The app theme. Light uses [shelterBlue] itself as primary; dark derives
/// a lighter blue from it, since the dark blue is hard to read on a dark
/// background.
ThemeData buildShelterTheme({Brightness brightness = Brightness.light}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: shelterBlue,
    brightness: brightness,
    primary: brightness == Brightness.light ? shelterBlue : null,
  );
  return ThemeData(
    colorScheme: scheme,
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
