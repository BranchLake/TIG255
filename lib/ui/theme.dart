import 'package:flutter/foundation.dart'
    show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

/// "Översikt" – the Shelter design system, round 3.
///
/// The idea: the app is a calm summary you can read at a glance in a dim
/// basement, like a health app's summary page. Big white tiles on a quiet
/// grey page (pure black at night), large clean type, one ring per phase
/// (see `design/rings.dart`), and details that rise as sheets over the
/// page instead of hiding it.
///
/// Colour still carries meaning, everywhere:
/// - **Orange** means "do this": the main action and the phase you are in.
/// - **Blue** is the library: official sources, citations, the PDFs.
/// - **Violet** is AI: everything an AI wrote is violet and says so.
/// - **Green** is done.
///
/// Depth instead of outlines: pressable things are white tiles or filled
/// capsules that dip a little when pressed; panels that only inform are
/// flat and tinted.

/// The civil defence sign colours (the international emblem).
const shelterBlue = Color(0xFF1D4E9E);
const shelterOrange = Color(0xFFF39200);

/// Font families bundled in assets/fonts (SIL OFL 1.1, unmodified).
///
/// Inter is drawn for screens: open shapes, tall lowercase, clear at
/// small sizes. Inter Display is its tighter cut for large titles and big
/// numbers, the way a phone's system face has a text and a display cut.
const bodyFont = 'Inter';
const displayFont = 'InterDisplay';

/// Inter's own disambiguation alternates, switched on everywhere: a
/// lowercase l with a tail and a capital I with serifs, so "Il1" never
/// blur together. The zero stays plain, so it never reads as the Swedish
/// letter Ø.
const legibleFeatures = [FontFeature('cv05'), FontFeature('cv08')];

/// The style for numbers that matter: progress counts and phase numbers.
/// Big, tight and with digits of equal width so counts don't jump.
TextStyle numeralStyle(
  BuildContext context, {
  double size = 32,
  Color? color,
}) => TextStyle(
  fontFamily: displayFont,
  fontSize: size,
  fontWeight: FontWeight.w800,
  height: 1,
  letterSpacing: -0.02 * size,
  color: color ?? Theme.of(context).colorScheme.onSurface,
  fontFeatures: const [...legibleFeatures, FontFeature.tabularFigures()],
);

/// The app's own colours beyond [ColorScheme].
@immutable
class ShelterPalette extends ThemeExtension<ShelterPalette> {
  const ShelterPalette({
    required this.action,
    required this.actionDeep,
    required this.onAction,
    required this.actionContainer,
    required this.onActionContainer,
    required this.done,
    required this.doneGlow,
    required this.onDone,
    required this.doneText,
    required this.doneContainer,
    required this.onDoneContainer,
    required this.citation,
    required this.onCitation,
    required this.citationEdge,
    required this.track,
    required this.card,
    required this.hairline,
    required this.glass,
    required this.shadow,
  });

  /// The main action ("do this"): an orange capsule that deepens from
  /// [action] to [actionDeep], with dark text.
  final Color action;
  final Color actionDeep;
  final Color onAction;

  /// A quiet orange tint, e.g. the selected tab.
  final Color actionContainer;
  final Color onActionContainer;

  /// Done: [done] fills rings and checkboxes ([onDone] for icons on it),
  /// [doneGlow] is the light end of a ring, [doneText] is green text on
  /// the page.
  final Color done;
  final Color doneGlow;
  final Color onDone;
  final Color doneText;
  final Color doneContainer;
  final Color onDoneContainer;

  /// Source chips and quotes: the library's own blue.
  final Color citation;
  final Color onCitation;
  final Color citationEdge;

  /// The empty part of a ring or bar.
  final Color track;

  /// Tiles: white by day, a lifted graphite at night.
  final Color card;

  /// Thin separators inside grouped lists.
  final Color hairline;

  /// The floating tab bar.
  final Color glass;

  /// The soft shadow under tiles (transparent at night).
  final Color shadow;

  static const light = ShelterPalette(
    action: Color(0xFFFF9F1C),
    actionDeep: Color(0xFFFF7F11),
    onAction: Color(0xFF1C1000),
    actionContainer: Color(0xFFFFEBD4),
    onActionContainer: Color(0xFF5A2A00),
    done: Color(0xFF1E9E55),
    doneGlow: Color(0xFF4FD487),
    onDone: Colors.white,
    doneText: Color(0xFF137A40),
    doneContainer: Color(0xFFDDF5E6),
    onDoneContainer: Color(0xFF0A3D20),
    citation: Color(0xFFE5EDFB),
    onCitation: Color(0xFF0B2C6B),
    citationEdge: Color(0xFFA8BFEA),
    track: Color(0xFFE4E8EE),
    card: Colors.white,
    hairline: Color(0xFFE0E4EA),
    glass: Color(0xF2FFFFFF),
    shadow: Color(0x221B2433),
  );

  static const dark = ShelterPalette(
    action: Color(0xFFFFA42E),
    actionDeep: Color(0xFFFF8A1F),
    onAction: Color(0xFF1C1000),
    actionContainer: Color(0xFF3D2508),
    onActionContainer: Color(0xFFFFD9B0),
    done: Color(0xFF30C26B),
    doneGlow: Color(0xFF86F2B0),
    onDone: Color(0xFF002812),
    doneText: Color(0xFF5EDB91),
    doneContainer: Color(0xFF0F2E1D),
    onDoneContainer: Color(0xFFC9F5DA),
    citation: Color(0xFF14233F),
    onCitation: Color(0xFFD3E1FF),
    citationEdge: Color(0xFF3A5A94),
    track: Color(0xFF262A31),
    card: Color(0xFF16191E),
    hairline: Color(0xFF2B2F36),
    glass: Color(0xF21E2128),
    shadow: Color(0x00000000),
  );

  static ShelterPalette of(BuildContext context) =>
      Theme.of(context).extension<ShelterPalette>() ?? light;

  /// The faint contact shadow under a tile: just enough to lift white off
  /// the grey page, like a sheet of paper on a desk. None at night, where
  /// tiles are lighter than the page.
  List<BoxShadow> get tileShadow => shadow.a == 0
      ? const []
      : [BoxShadow(color: shadow, blurRadius: 3, offset: const Offset(0, 1))];

  /// The orange gradient of the main action.
  LinearGradient get actionGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [action, actionDeep],
  );

  @override
  ShelterPalette copyWith() => this;

  @override
  ShelterPalette lerp(ShelterPalette? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return ShelterPalette(
      action: l(action, other.action),
      actionDeep: l(actionDeep, other.actionDeep),
      onAction: l(onAction, other.onAction),
      actionContainer: l(actionContainer, other.actionContainer),
      onActionContainer: l(onActionContainer, other.onActionContainer),
      done: l(done, other.done),
      doneGlow: l(doneGlow, other.doneGlow),
      onDone: l(onDone, other.onDone),
      doneText: l(doneText, other.doneText),
      doneContainer: l(doneContainer, other.doneContainer),
      onDoneContainer: l(onDoneContainer, other.onDoneContainer),
      citation: l(citation, other.citation),
      onCitation: l(onCitation, other.onCitation),
      citationEdge: l(citationEdge, other.citationEdge),
      track: l(track, other.track),
      card: l(card, other.card),
      hairline: l(hairline, other.hairline),
      glass: l(glass, other.glass),
      shadow: l(shadow, other.shadow),
    );
  }
}

/// The shape of a tile drawn as a [Material]: rounded, with a hairline
/// edge at night (where there is no shadow to lift it).
ShapeBorder tileShape(BuildContext context, {double radius = 22}) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(radius),
    side: dark
        ? BorderSide(color: ShelterPalette.of(context).hairline)
        : BorderSide.none,
  );
}

/// The violet capsule for the main action that asks the AI (e.g.
/// "Bedöm med AI"): AI is violet everywhere.
ButtonStyle aiFilledButtonStyle(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return ButtonStyle(
    backgroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? scheme.surfaceContainerHigh
          : scheme.tertiary,
    ),
    foregroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? scheme.onSurfaceVariant
          : scheme.onTertiary,
    ),
    iconColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? scheme.onSurfaceVariant
          : scheme.onTertiary,
    ),
  );
}

/// The round send button: an orange disc, flat grey when disabled.
ButtonStyle roundActionStyle(BuildContext context, {double size = 56}) {
  final scheme = Theme.of(context).colorScheme;
  final palette = ShelterPalette.of(context);
  return ButtonStyle(
    minimumSize: WidgetStatePropertyAll(Size(size, size)),
    backgroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? scheme.surfaceContainerHigh
          : palette.action,
    ),
    foregroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? scheme.onSurfaceVariant
          : palette.onAction,
    ),
    iconColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? scheme.onSurfaceVariant
          : palette.onAction,
    ),
    shape: const WidgetStatePropertyAll(CircleBorder()),
  );
}

/// Light theme: white tiles on a quiet cool-grey page.
ThemeData buildShelterTheme() => _build(Brightness.light);

/// Dark theme, for a dim basement: a pure black page that gives off no
/// light, with lifted graphite tiles and colours dimmed just enough.
ThemeData buildShelterDarkTheme() => _build(Brightness.dark);

ThemeData _build(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final palette = dark ? ShelterPalette.dark : ShelterPalette.light;
  final scheme = dark
      ? const ColorScheme(
          brightness: Brightness.dark,
          primary: Color(0xFFFFB066),
          onPrimary: Color(0xFF3A1C00),
          primaryContainer: Color(0xFF3D2508),
          onPrimaryContainer: Color(0xFFFFD9B0),
          secondary: Color(0xFF93B6FF),
          onSecondary: Color(0xFF062259),
          secondaryContainer: Color(0xFF14233F),
          onSecondaryContainer: Color(0xFFD3E1FF),
          tertiary: Color(0xFFC3B2FF),
          onTertiary: Color(0xFF2A1470),
          tertiaryContainer: Color(0xFF261D4A),
          onTertiaryContainer: Color(0xFFE9E2FF),
          error: Color(0xFFFFB4AB),
          onError: Color(0xFF690005),
          errorContainer: Color(0xFF8C1D18),
          onErrorContainer: Color(0xFFFFDAD6),
          surface: Colors.black,
          onSurface: Color(0xFFF2F4F7),
          onSurfaceVariant: Color(0xFFA6AEBB),
          surfaceContainerLowest: Colors.black,
          surfaceContainerLow: Color(0xFF16191E),
          surfaceContainer: Color(0xFF1D2026),
          surfaceContainerHigh: Color(0xFF262A31),
          surfaceContainerHighest: Color(0xFF30343C),
          outline: Color(0xFF8B94A3),
          outlineVariant: Color(0xFF30343C),
          inverseSurface: Color(0xFFF2F4F7),
          onInverseSurface: Color(0xFF10161F),
          inversePrimary: Color(0xFF9A4A00),
          surfaceTint: Colors.transparent,
          shadow: Colors.black,
          scrim: Colors.black,
        )
      : const ColorScheme(
          brightness: Brightness.light,
          primary: Color(0xFFA84700),
          onPrimary: Colors.white,
          primaryContainer: Color(0xFFFFEBD4),
          onPrimaryContainer: Color(0xFF5A2A00),
          secondary: shelterBlue,
          onSecondary: Colors.white,
          secondaryContainer: Color(0xFFE5EDFB),
          onSecondaryContainer: Color(0xFF0B2C6B),
          tertiary: Color(0xFF6A45E0),
          onTertiary: Colors.white,
          tertiaryContainer: Color(0xFFEFEAFF),
          onTertiaryContainer: Color(0xFF24105E),
          error: Color(0xFFC0261D),
          onError: Colors.white,
          errorContainer: Color(0xFFFFE2DE),
          onErrorContainer: Color(0xFF410E0B),
          surface: Color(0xFFF1F3F6),
          onSurface: Color(0xFF10161F),
          onSurfaceVariant: Color(0xFF555E6C),
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: Colors.white,
          surfaceContainer: Color(0xFFE8EBF0),
          surfaceContainerHigh: Color(0xFFDFE3E9),
          surfaceContainerHighest: Color(0xFFD4D9E0),
          outline: Color(0xFF7A8391),
          outlineVariant: Color(0xFFD4D9E0),
          inverseSurface: Color(0xFF1C2129),
          onInverseSurface: Color(0xFFF2F4F7),
          inversePrimary: Color(0xFFFFB066),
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
  TextStyle text(
    TextStyle? s,
    double size, {
    double height = 1.4,
    FontWeight weight = FontWeight.w400,
    double tracking = 0,
  }) => (s ?? const TextStyle()).copyWith(
    fontFamily: bodyFont,
    fontSize: size,
    fontWeight: weight,
    height: height,
    letterSpacing: tracking,
    fontFeatures: legibleFeatures,
  );
  TextStyle display(
    TextStyle? s,
    double size, {
    double height = 1.12,
    FontWeight weight = FontWeight.w700,
  }) => (s ?? const TextStyle()).copyWith(
    fontFamily: displayFont,
    fontSize: size,
    fontWeight: weight,
    height: height,
    // Large type is set a little tighter, like a phone's display cut.
    letterSpacing: -0.016 * size,
    fontFeatures: legibleFeatures,
  );
  final textTheme = t.copyWith(
    displayLarge: display(
      t.displayLarge,
      60,
      height: 1,
      weight: FontWeight.w800,
    ),
    displayMedium: display(
      t.displayMedium,
      48,
      height: 1,
      weight: FontWeight.w800,
    ),
    displaySmall: display(t.displaySmall, 38, height: 1.05),
    headlineLarge: display(t.headlineLarge, 34),
    headlineMedium: display(t.headlineMedium, 28),
    headlineSmall: display(t.headlineSmall, 24, height: 1.17),
    titleLarge: text(t.titleLarge, 20, height: 1.25, weight: FontWeight.w700),
    titleMedium: text(t.titleMedium, 17, height: 1.3, weight: FontWeight.w600),
    titleSmall: text(t.titleSmall, 15, height: 1.3, weight: FontWeight.w600),
    bodyLarge: text(t.bodyLarge, 17, height: 1.45),
    bodyMedium: text(t.bodyMedium, 15, height: 1.45),
    bodySmall: text(
      t.bodySmall,
      13.5,
      height: 1.4,
    ).copyWith(color: scheme.onSurfaceVariant),
    labelLarge: text(t.labelLarge, 16, height: 1.25, weight: FontWeight.w600),
    labelMedium: text(t.labelMedium, 14, height: 1.25, weight: FontWeight.w600),
    labelSmall: text(
      t.labelSmall,
      12,
      height: 1.25,
      weight: FontWeight.w600,
      tracking: 0.1,
    ),
  );

  return base.copyWith(
    textTheme: textTheme,
    extensions: [palette],
    scaffoldBackgroundColor: scheme.surface,
    visualDensity: VisualDensity.standard,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      toolbarHeight: 64,
      iconTheme: IconThemeData(color: scheme.onSurface, size: 26),
      actionsIconTheme: IconThemeData(color: scheme.onSurface),
      titleTextStyle: textTheme.headlineMedium?.copyWith(
        color: scheme.onSurface,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 68,
      indicatorColor: palette.actionContainer,
      indicatorShape: const StadiumBorder(),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 26,
          color: states.contains(WidgetState.selected)
              ? palette.onActionContainer
              : scheme.onSurfaceVariant,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return textTheme.labelMedium?.copyWith(
          fontSize: 13,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
        );
      }),
    ),
    cardTheme: CardThemeData(
      color: palette.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: dark ? BorderSide(color: palette.hairline) : BorderSide.none,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size.fromHeight(56)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? scheme.surfaceContainerHigh
              : (states.contains(WidgetState.pressed)
                    ? palette.actionDeep
                    : palette.action),
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? scheme.onSurfaceVariant
              : palette.onAction,
        ),
        overlayColor: WidgetStatePropertyAll(
          palette.onAction.withValues(alpha: 0.06),
        ),
        textStyle: WidgetStatePropertyAll(
          textTheme.labelLarge?.copyWith(
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        iconSize: const WidgetStatePropertyAll(22),
        elevation: const WidgetStatePropertyAll(0),
        shape: const WidgetStatePropertyAll(StadiumBorder()),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size.fromHeight(52)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        ),
        // A tinted capsule: clearly a button, quieter than the orange one.
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? Colors.transparent
              : (dark ? scheme.surfaceContainerHigh : palette.card),
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? scheme.onSurfaceVariant
              : scheme.onSurface,
        ),
        iconColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? scheme.onSurfaceVariant
              : scheme.onSurface,
        ),
        textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
        iconSize: const WidgetStatePropertyAll(22),
        side: WidgetStateProperty.resolveWith(
          (states) => BorderSide(
            color: states.contains(WidgetState.disabled)
                ? scheme.outlineVariant
                : scheme.outline.withValues(alpha: dark ? 0.6 : 0.55),
            width: 1.5,
          ),
        ),
        shape: const WidgetStatePropertyAll(StadiumBorder()),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        foregroundColor: dark ? scheme.secondary : shelterBlue,
        textStyle: textTheme.labelLarge?.copyWith(
          decoration: TextDecoration.underline,
          decorationThickness: 1.5,
        ),
        shape: const StadiumBorder(),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: palette.action,
      foregroundColor: palette.onAction,
      elevation: 2,
      shape: const StadiumBorder(),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: palette.card,
      side: BorderSide(color: scheme.outlineVariant),
      shape: const StadiumBorder(),
      labelStyle: textTheme.labelMedium?.copyWith(color: scheme.onSurface),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
        textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
        side: WidgetStatePropertyAll(
          BorderSide(color: scheme.outline.withValues(alpha: 0.55)),
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.actionContainer
              : palette.card,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.onActionContainer
              : scheme.onSurface,
        ),
        iconColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.onActionContainer
              : scheme.onSurface,
        ),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: const CircleBorder(),
      side: BorderSide(color: scheme.outline, width: 2),
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? palette.done : null,
      ),
      checkColor: WidgetStatePropertyAll(palette.onDone),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? scheme.primary
            : scheme.onSurfaceVariant,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? Colors.white : null,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? palette.done : null,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: dark ? palette.action : scheme.primary,
      linearTrackColor: palette.track,
      circularTrackColor: Colors.transparent,
      linearMinHeight: 8,
      borderRadius: BorderRadius.circular(4),
    ),
    listTileTheme: ListTileThemeData(
      minVerticalPadding: 12,
      titleTextStyle: textTheme.titleMedium?.copyWith(color: scheme.onSurface),
      subtitleTextStyle: textTheme.bodyMedium?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
      leadingAndTrailingTextStyle: textTheme.bodyMedium?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
      iconColor: scheme.onSurface,
    ),
    dividerTheme: DividerThemeData(color: palette.hairline, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.outline, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.outline, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.secondary, width: 2.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.error, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.error, width: 2.5),
      ),
      // Validation errors must be readable in full, also with large text.
      errorMaxLines: 4,
      hintMaxLines: 2,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: textTheme.bodyMedium?.copyWith(
        color: scheme.onInverseSurface,
      ),
      actionTextColor: dark ? const Color(0xFF9A4A00) : palette.action,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: palette.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: textTheme.headlineSmall?.copyWith(
        color: scheme.onSurface,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: scheme.outline,
      dragHandleSize: const Size(40, 5),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    tooltipTheme: TooltipThemeData(
      textStyle: textTheme.bodySmall?.copyWith(color: scheme.onInverseSurface),
      decoration: BoxDecoration(
        color: scheme.inverseSurface,
        borderRadius: BorderRadius.circular(10),
      ),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
  );
}

/// Shows the bundled fonts' licence on Flutter's licence page.
void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Inter',
    ], await rootBundle.loadString('assets/fonts/OFL-Inter.txt'));
  });
}
