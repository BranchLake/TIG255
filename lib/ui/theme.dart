import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart'
    show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

/// "Skyddsrumsskylt" – the Shelter design system.
///
/// The idea: the app looks like the signage painted on a shelter's
/// concrete: signal yellow, ink, stencilled numbers and hazard tape.
///
/// Colour carries meaning, everywhere:
/// - **Yellow** is the library path: steps, sources, the main action.
/// - **Violet** is AI: everything an AI wrote is violet and says so.
/// - **Green** is done.
///
/// Shape carries meaning too: **a hard bottom edge means you can press
/// it** (see [KeycapBorder]). Panels that only inform are flat.

/// The civil defence sign colours (the international emblem).
const shelterBlue = Color(0xFF1D4E9E);
const shelterOrange = Color(0xFFF39200);

/// Signal yellow, as on shelter signs and threshold tape.
const signalYellow = Color(0xFFFFD60A);

/// The ink of the stencil: text, edges and the navigation dock.
const ink = Color(0xFF1C1E23);

/// Font families bundled in assets/fonts (SIL OFL 1.1).
const bodyFont = 'FamiljenGrotesk';
const stencilFont = 'BigShouldersStencil';

/// The app's own colours beyond [ColorScheme].
@immutable
class ShelterPalette extends ThemeExtension<ShelterPalette> {
  const ShelterPalette({
    required this.signal,
    required this.onSignal,
    required this.edge,
    required this.done,
    required this.onDone,
    required this.doneContainer,
    required this.onDoneContainer,
    required this.citation,
    required this.onCitation,
    required this.tapeTrack,
    required this.tapeStripe,
    required this.dock,
    required this.onDock,
  });

  final Color signal;
  final Color onSignal;

  /// The hard edge under everything that can be pressed.
  final Color edge;

  final Color done;
  final Color onDone;
  final Color doneContainer;
  final Color onDoneContainer;

  /// Source chips: the library's own colour.
  final Color citation;
  final Color onCitation;

  /// The empty part of a tape gauge, and its stripes.
  final Color tapeTrack;
  final Color tapeStripe;

  /// The navigation dock.
  final Color dock;
  final Color onDock;

  static const light = ShelterPalette(
    signal: signalYellow,
    onSignal: ink,
    edge: ink,
    done: Color(0xFF13734D),
    onDone: Colors.white,
    doneContainer: Color(0xFFD9F2E5),
    onDoneContainer: Color(0xFF07331F),
    citation: Color(0xFFFFF1A8),
    onCitation: ink,
    tapeTrack: Color(0xFFFFF4BF),
    tapeStripe: Color(0x331C1E23),
    dock: ink,
    onDock: Color(0xFFC9CBD0),
  );

  static const dark = ShelterPalette(
    signal: signalYellow,
    onSignal: ink,
    edge: Color(0xFF4A505A),
    done: Color(0xFF63D6A2),
    onDone: Color(0xFF00391F),
    doneContainer: Color(0xFF173528),
    onDoneContainer: Color(0xFFC4F1DA),
    citation: Color(0xFF3A3416),
    onCitation: Color(0xFFFFE680),
    tapeTrack: Color(0xFF2B2D22),
    tapeStripe: Color(0x40FFD60A),
    dock: Color(0xFF24272D),
    onDock: Color(0xFFB9BCC3),
  );

  static ShelterPalette of(BuildContext context) =>
      Theme.of(context).extension<ShelterPalette>() ?? light;

  @override
  ShelterPalette copyWith() => this;

  @override
  ShelterPalette lerp(ShelterPalette? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return ShelterPalette(
      signal: l(signal, other.signal),
      onSignal: l(onSignal, other.onSignal),
      edge: l(edge, other.edge),
      done: l(done, other.done),
      onDone: l(onDone, other.onDone),
      doneContainer: l(doneContainer, other.doneContainer),
      onDoneContainer: l(onDoneContainer, other.onDoneContainer),
      citation: l(citation, other.citation),
      onCitation: l(onCitation, other.onCitation),
      tapeTrack: l(tapeTrack, other.tapeTrack),
      tapeStripe: l(tapeStripe, other.tapeStripe),
      dock: l(dock, other.dock),
      onDock: l(onDock, other.onDock),
    );
  }
}

/// A rounded rectangle with a hard "lip" along its bottom edge, like a
/// key on a keyboard. Used for everything that can be pressed; a pressed
/// key gets a thinner lip, so it looks pushed in.
class KeycapBorder extends OutlinedBorder {
  const KeycapBorder({
    super.side = BorderSide.none,
    this.radius = 16,
    this.lip = 4,
  });

  final double radius;
  final double lip;

  RRect _rrect(Rect rect) =>
      RRect.fromRectAndRadius(rect, Radius.circular(radius));

  @override
  EdgeInsetsGeometry get dimensions =>
      EdgeInsets.fromLTRB(side.width, side.width, side.width, side.width + lip);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRRect(_rrect(rect).deflate(side.strokeInset));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRRect(_rrect(rect));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none && lip == 0) return;
    final outer = _rrect(rect);
    if (lip > 0) {
      canvas.save();
      canvas.clipRRect(outer);
      canvas.drawRect(
        Rect.fromLTRB(rect.left, rect.bottom - lip - side.width, rect.right,
            rect.bottom),
        Paint()..color = side.color,
      );
      canvas.restore();
    }
    if (side.style != BorderStyle.none && side.width > 0) {
      canvas.drawRRect(outer.deflate(side.strokeInset), side.toPaint());
    }
  }

  @override
  ShapeBorder scale(double t) =>
      KeycapBorder(side: side.scale(t), radius: radius * t, lip: lip * t);

  @override
  KeycapBorder copyWith({BorderSide? side, double? radius, double? lip}) =>
      KeycapBorder(
        side: side ?? this.side,
        radius: radius ?? this.radius,
        lip: lip ?? this.lip,
      );

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) {
    if (a is KeycapBorder) {
      return KeycapBorder(
        side: BorderSide.lerp(a.side, side, t),
        radius: lerpDouble(a.radius, radius, t)!,
        lip: lerpDouble(a.lip, lip, t)!,
      );
    }
    return super.lerpFrom(a, t);
  }

  @override
  bool operator ==(Object other) =>
      other is KeycapBorder &&
      other.side == side &&
      other.radius == radius &&
      other.lip == lip;

  @override
  int get hashCode => Object.hash(side, radius, lip);
}

/// The shape of a pressable card: an edge in [ShelterPalette.edge].
KeycapBorder keycapCard(BuildContext context,
        {double radius = 20, double lip = 5, bool pressed = false}) =>
    KeycapBorder(
      side: BorderSide(color: ShelterPalette.of(context).edge, width: 2),
      radius: radius,
      lip: pressed ? 1 : lip,
    );

/// Light theme: paper and signal-yellow top bars.
ThemeData buildShelterTheme() => _build(Brightness.light);

/// Dark theme, for a dim basement: graphite, yellow only where it matters.
ThemeData buildShelterDarkTheme() => _build(Brightness.dark);

ThemeData _build(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final palette = dark ? ShelterPalette.dark : ShelterPalette.light;
  final scheme = dark
      ? const ColorScheme(
          brightness: Brightness.dark,
          primary: signalYellow,
          onPrimary: ink,
          primaryContainer: Color(0xFF3A3416),
          onPrimaryContainer: Color(0xFFFFE680),
          secondary: Color(0xFFB9BCC3),
          onSecondary: ink,
          secondaryContainer: Color(0xFF31363E),
          onSecondaryContainer: Color(0xFFEDEEE9),
          tertiary: Color(0xFFC3B4FF),
          onTertiary: Color(0xFF2A1A70),
          tertiaryContainer: Color(0xFF2D2462),
          onTertiaryContainer: Color(0xFFE7DFFF),
          error: Color(0xFFFFB4AB),
          onError: Color(0xFF690005),
          errorContainer: Color(0xFF93000A),
          onErrorContainer: Color(0xFFFFDAD6),
          surface: Color(0xFF14161A),
          onSurface: Color(0xFFEDEEE9),
          onSurfaceVariant: Color(0xFFB9BCC3),
          surfaceContainerLowest: Color(0xFF0F1114),
          surfaceContainerLow: Color(0xFF1B1E23),
          surfaceContainer: Color(0xFF1F2328),
          surfaceContainerHigh: Color(0xFF282C33),
          surfaceContainerHighest: Color(0xFF31363E),
          outline: Color(0xFF8A8E96),
          outlineVariant: Color(0xFF3D424A),
          inverseSurface: Color(0xFFEDEEE9),
          onInverseSurface: ink,
          inversePrimary: Color(0xFF6B5A00),
          surfaceTint: Colors.transparent,
          shadow: Colors.black,
          scrim: Colors.black,
        )
      : const ColorScheme(
          brightness: Brightness.light,
          primary: ink,
          onPrimary: signalYellow,
          primaryContainer: signalYellow,
          onPrimaryContainer: ink,
          secondary: Color(0xFF4A4D55),
          onSecondary: Colors.white,
          secondaryContainer: Color(0xFFE1E2DD),
          onSecondaryContainer: ink,
          tertiary: Color(0xFF5B3FD0),
          onTertiary: Colors.white,
          tertiaryContainer: Color(0xFFECE6FF),
          onTertiaryContainer: Color(0xFF22125E),
          error: Color(0xFFB3261E),
          onError: Colors.white,
          errorContainer: Color(0xFFFFDAD6),
          onErrorContainer: Color(0xFF410E0B),
          surface: Color(0xFFF1F2EE),
          onSurface: ink,
          onSurfaceVariant: Color(0xFF4A4D55),
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: Colors.white,
          surfaceContainer: Color(0xFFE8E9E4),
          surfaceContainerHigh: Color(0xFFE1E2DD),
          surfaceContainerHighest: Color(0xFFD9DAD4),
          outline: Color(0xFF74777F),
          outlineVariant: Color(0xFFC5C7CC),
          inverseSurface: ink,
          onInverseSurface: Color(0xFFF1F2EE),
          inversePrimary: signalYellow,
          surfaceTint: Colors.transparent,
          shadow: Colors.black,
          scrim: Colors.black,
        );

  final base = ThemeData(
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: bodyFont,
  );
  final t = base.textTheme;
  TextStyle stencil(TextStyle? s, double size, {double height = 1.05}) =>
      (s ?? const TextStyle()).copyWith(
        fontFamily: stencilFont,
        fontSize: size,
        fontWeight: FontWeight.w800,
        height: height,
        letterSpacing: 0.2,
      );
  final textTheme = t.copyWith(
    displayLarge: stencil(t.displayLarge, 88, height: 0.95),
    displayMedium: stencil(t.displayMedium, 64, height: 0.95),
    displaySmall: stencil(t.displaySmall, 48, height: 1),
    headlineLarge: stencil(t.headlineLarge, 40),
    headlineMedium: stencil(t.headlineMedium, 34),
    headlineSmall: stencil(t.headlineSmall, 30, height: 1.1),
    titleLarge: t.titleLarge
        ?.copyWith(fontSize: 22, fontWeight: FontWeight.w700, height: 1.25),
    titleMedium: t.titleMedium?.copyWith(
        fontSize: 18, fontWeight: FontWeight.w700, height: 1.3,
        letterSpacing: 0),
    titleSmall: t.titleSmall?.copyWith(
        fontSize: 15, fontWeight: FontWeight.w700, height: 1.3,
        letterSpacing: 0),
    bodyLarge: t.bodyLarge?.copyWith(
        fontSize: 17, height: 1.45, letterSpacing: 0),
    bodyMedium: t.bodyMedium?.copyWith(
        fontSize: 15, height: 1.45, letterSpacing: 0),
    bodySmall: t.bodySmall?.copyWith(
        fontSize: 13.5, height: 1.4, letterSpacing: 0,
        color: scheme.onSurfaceVariant),
    labelLarge: t.labelLarge?.copyWith(
        fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 0),
    labelMedium: t.labelMedium?.copyWith(
        fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 0),
    labelSmall: t.labelSmall?.copyWith(
        fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.1),
  );

  final edge = BorderSide(color: palette.edge, width: 2);
  WidgetStateProperty<OutlinedBorder> keycap(double radius, double lip,
          {BorderSide? side}) =>
      WidgetStateProperty.resolveWith((states) => KeycapBorder(
            side: states.contains(WidgetState.disabled)
                ? BorderSide(color: scheme.outlineVariant, width: 2)
                : (side ?? edge),
            radius: radius,
            lip: states.contains(WidgetState.pressed) ? 1 : lip,
          ));

  return base.copyWith(
    textTheme: textTheme,
    extensions: [palette],
    scaffoldBackgroundColor: scheme.surface,
    visualDensity: VisualDensity.standard,
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? const Color(0xFF1B1E23) : signalYellow,
      foregroundColor: dark ? signalYellow : ink,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      toolbarHeight: 64,
      iconTheme: IconThemeData(color: dark ? signalYellow : ink),
      actionsIconTheme: IconThemeData(color: dark ? signalYellow : ink),
      titleTextStyle: textTheme.headlineSmall
          ?.copyWith(color: dark ? signalYellow : ink),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: palette.dock,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 72,
      indicatorColor: signalYellow,
      indicatorShape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            size: 26,
            color: states.contains(WidgetState.selected) ? ink : palette.onDock,
          )),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return textTheme.labelMedium?.copyWith(
          fontSize: 13,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          color: selected ? signalYellow : palette.onDock,
        );
      }),
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainerLow,
      elevation: 0,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size.fromHeight(56)),
        padding: const WidgetStatePropertyAll(
            EdgeInsets.fromLTRB(20, 12, 20, 14)),
        backgroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.disabled)
                ? scheme.surfaceContainerHigh
                : signalYellow),
        foregroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.disabled)
                ? scheme.onSurfaceVariant
                : ink),
        overlayColor: WidgetStatePropertyAll(ink.withValues(alpha: 0.08)),
        textStyle: WidgetStatePropertyAll(
            textTheme.labelLarge?.copyWith(fontSize: 17)),
        iconSize: const WidgetStatePropertyAll(22),
        elevation: const WidgetStatePropertyAll(0),
        shape: keycap(16, 5, side: const BorderSide(color: ink, width: 2)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size.fromHeight(52)),
        padding: const WidgetStatePropertyAll(
            EdgeInsets.fromLTRB(18, 10, 18, 12)),
        backgroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.disabled)
                ? Colors.transparent
                : scheme.surfaceContainerLow),
        foregroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.disabled)
                ? scheme.onSurfaceVariant
                : scheme.onSurface),
        textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
        iconSize: const WidgetStatePropertyAll(22),
        side: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.disabled)
                ? BorderSide(color: scheme.outlineVariant, width: 2)
                : edge),
        shape: keycap(14, 4),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        foregroundColor: scheme.onSurface,
        textStyle: textTheme.labelLarge?.copyWith(
          decoration: TextDecoration.underline,
          decorationThickness: 2,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: signalYellow,
      foregroundColor: ink,
      elevation: 0,
      shape: KeycapBorder(side: const BorderSide(color: ink, width: 2)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      side: BorderSide(color: scheme.outline),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      labelStyle: textTheme.labelMedium?.copyWith(color: scheme.onSurface),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
        textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
        side: WidgetStatePropertyAll(BorderSide(color: palette.edge, width: 2)),
        backgroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? signalYellow : null),
        foregroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? ink : scheme.onSurface),
        iconColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? ink : scheme.onSurface),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      side: BorderSide(color: scheme.onSurface, width: 2.5),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.onSurfaceVariant),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) ? ink : null),
      trackColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) ? signalYellow : null),
      trackOutlineColor: WidgetStatePropertyAll(palette.edge),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: dark ? signalYellow : ink,
      linearTrackColor: palette.tapeTrack,
      circularTrackColor: Colors.transparent,
      linearMinHeight: 8,
      borderRadius: BorderRadius.circular(4),
    ),
    listTileTheme: ListTileThemeData(
      minVerticalPadding: 12,
      titleTextStyle: textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600, color: scheme.onSurface),
      subtitleTextStyle:
          textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      leadingAndTrailingTextStyle:
          textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      iconColor: scheme.onSurface,
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.outline, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.outline, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.primary, width: 3),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.error, width: 2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.error, width: 3),
      ),
      // Validation errors must be readable in full, also with large text.
      errorMaxLines: 4,
      hintMaxLines: 2,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: scheme.inverseSurface,
      contentTextStyle:
          textTheme.bodyMedium?.copyWith(color: scheme.onInverseSurface),
      actionTextColor: dark ? ink : signalYellow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: edge,
      ),
      titleTextStyle: textTheme.titleLarge?.copyWith(color: scheme.onSurface),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
    ),
    tooltipTheme: TooltipThemeData(
      textStyle: textTheme.bodySmall?.copyWith(color: scheme.onInverseSurface),
      decoration: BoxDecoration(
        color: scheme.inverseSurface,
        borderRadius: BorderRadius.circular(8),
      ),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      },
    ),
  );
}

/// Shows the bundled fonts' licences on Flutter's licence page.
void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final (name, file) in [
      ('Familjen Grotesk', 'assets/fonts/OFL-FamiljenGrotesk.txt'),
      ('Big Shoulders Stencil', 'assets/fonts/OFL-BigShouldersStencil.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks(
          [name], await rootBundle.loadString(file));
    }
  });
}
