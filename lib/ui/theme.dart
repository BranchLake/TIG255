import 'package:flutter/foundation.dart'
    show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

/// "Fasljus" – the Shelter design system, round 4.
///
/// Dark first, for a dim basement: a black page that gives off no light,
/// crisp type and monochrome controls. Colour is never decoration on a
/// control. It means one of two things:
///
/// - **A place.** Each of the five phases has its own light (see
///   [PhaseTone]): its card on the Guide is a deep gradient in that
///   colour, its pages are washed in it from the top, and the bar with
///   the ongoing step glows in it. Where you are is always the colour
///   around you.
/// - **A role**, the same everywhere: **green** is done, **blue** is the
///   library (sources, citations, the PDFs), **violet** is AI and always
///   says so.
///
/// The main action ("do this") is the brightest thing on the screen: a
/// white capsule at night, an ink-black one by day.

/// The civil defence sign colours (the international emblem).
const shelterBlue = Color(0xFF1D4E9E);
const shelterOrange = Color(0xFFF39200);

/// Font families bundled in assets/fonts (SIL OFL 1.1, unmodified).
///
/// Geist is one sharp grotesque for everything: Regular to SemiBold for
/// reading, Black for the big numbers.
const bodyFont = 'Geist';
const displayFont = 'Geist';

/// Geist's own legibility alternates, switched on everywhere: a lowercase
/// l with a tail (ss03) and a capital I with serifs (ss05), so "Il1"
/// never blur together.
const legibleFeatures = [FontFeature('ss03'), FontFeature('ss05')];

/// The style for numbers that matter: progress counts and phase numbers.
/// Big, black-weight and tight, with digits of equal width so counts
/// don't jump.
TextStyle numeralStyle(
  BuildContext context, {
  double size = 32,
  Color? color,
  FontWeight weight = FontWeight.w900,
}) => TextStyle(
  fontFamily: displayFont,
  fontSize: size,
  fontWeight: weight,
  height: 1,
  letterSpacing: -0.045 * size,
  color: color ?? Theme.of(context).colorScheme.onSurface,
  fontFeatures: const [...legibleFeatures, FontFeature.tabularFigures()],
);

/// One phase's own light. The phase's colour says where you are; it
/// never carries a role (done, library, AI), so those stay readable.
@immutable
class PhaseTone {
  const PhaseTone({
    required this.accent,
    required this.ink,
    required this.deep,
    required this.deeper,
  });

  /// The bright light: bars, numbers and glows on the black page.
  final Color accent;

  /// The same hue dark enough for text and bars on the light page.
  final Color ink;

  /// The phase card's gradient, light to dark; white text passes AA on
  /// both.
  final Color deep;
  final Color deeper;

  /// Ember, amber, air, current and water: one per phase, in order.
  static const all = [
    PhaseTone(
      accent: Color(0xFFFF7A45),
      ink: Color(0xFFA3360A),
      deep: Color(0xFFC2410C),
      deeper: Color(0xFF3B1206),
    ),
    PhaseTone(
      accent: Color(0xFFFFC145),
      ink: Color(0xFF8A4A00),
      deep: Color(0xFFA75A06),
      deeper: Color(0xFF341A03),
    ),
    PhaseTone(
      accent: Color(0xFF2FD9C8),
      ink: Color(0xFF0B6B64),
      deep: Color(0xFF0E7C74),
      deeper: Color(0xFF062A28),
    ),
    PhaseTone(
      accent: Color(0xFFFF5C9A),
      ink: Color(0xFFA3134F),
      deep: Color(0xFFB3165A),
      deeper: Color(0xFF3E0920),
    ),
    PhaseTone(
      accent: Color(0xFF5B8CFF),
      ink: Color(0xFF1D47C4),
      deep: Color(0xFF1E48C8),
      deeper: Color(0xFF0B1641),
    ),
  ];

  /// The tone of the phase with [order] (1-based).
  static PhaseTone forOrder(int order) =>
      all[(order - 1).clamp(0, 1 << 30) % all.length];

  /// The tone's colour for text, bars and icons on the page.
  Color on(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? accent : ink;

  /// The phase card: a deep gradient, like a bank card in the phase's
  /// colour.
  LinearGradient get cardGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [deep, deeper],
  );

  /// The top of a phase's pages: the phase's light falling from above.
  Color wash(BuildContext context) {
    final theme = Theme.of(context);
    return theme.brightness == Brightness.dark
        ? Color.lerp(Colors.black, deep, 0.45)!
        : Color.lerp(theme.colorScheme.surface, accent, 0.3)!;
  }

  /// A soft glow in the phase's colour, at night only.
  List<BoxShadow> glow(BuildContext context, {double strength = 1}) =>
      Theme.of(context).brightness == Brightness.dark
      ? [
          BoxShadow(
            color: accent.withValues(alpha: 0.32 * strength),
            blurRadius: 28,
            spreadRadius: -4,
          ),
        ]
      : const [];
}

/// The app's colours beyond [ColorScheme].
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

  /// The main action ("do this"): the brightest thing on the screen, a
  /// white capsule at night and an ink-black one by day.
  final Color action;
  final Color actionDeep;
  final Color onAction;

  /// A quiet neutral fill, e.g. the selected tab.
  final Color actionContainer;
  final Color onActionContainer;

  /// Done: [done] fills checkboxes and bars ([onDone] for icons on it),
  /// [doneGlow] is its light end, [doneText] is green text on the page.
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

  /// The empty part of a bar.
  final Color track;

  /// Cards and list groups: white by day, a lifted graphite at night.
  final Color card;

  /// Thin separators and card edges.
  final Color hairline;

  /// Bars that float over the page: the tab bar, the done bar.
  final Color glass;

  /// The contact shadow under a card (none at night).
  final Color shadow;

  static const light = ShelterPalette(
    action: Color(0xFF0C0D10),
    actionDeep: Color(0xFF2A2C33),
    onAction: Colors.white,
    actionContainer: Color(0xFFE4E4E8),
    onActionContainer: Color(0xFF0C0D10),
    done: Color(0xFF1ED760),
    doneGlow: Color(0xFF7BF0A6),
    onDone: Color(0xFF00230F),
    doneText: Color(0xFF0B7A36),
    doneContainer: Color(0xFFD9F7E4),
    onDoneContainer: Color(0xFF00391A),
    citation: Color(0xFFE8EFFF),
    onCitation: Color(0xFF0A3A8F),
    citationEdge: Color(0xFFB9CCF5),
    track: Color(0xFFE1E1E5),
    card: Colors.white,
    hairline: Color(0xFFE3E4E8),
    glass: Color(0xF5FFFFFF),
    shadow: Color(0x1A0C0D10),
  );

  static const dark = ShelterPalette(
    action: Color(0xFFF5F5F7),
    actionDeep: Color(0xFFD9DAE0),
    onAction: Colors.black,
    actionContainer: Color(0xFF26272B),
    onActionContainer: Colors.white,
    done: Color(0xFF1ED760),
    doneGlow: Color(0xFF7BF0A6),
    onDone: Color(0xFF00230F),
    doneText: Color(0xFF3BE477),
    doneContainer: Color(0xFF0B2A17),
    onDoneContainer: Color(0xFFC6F6D7),
    citation: Color(0xFF0E1B33),
    onCitation: Color(0xFFBCD3FF),
    citationEdge: Color(0xFF29487F),
    track: Color(0xFF24252A),
    card: Color(0xFF111214),
    hairline: Color(0xFF25262B),
    glass: Color(0xF50B0C0E),
    shadow: Color(0x00000000),
  );

  static ShelterPalette of(BuildContext context) =>
      Theme.of(context).extension<ShelterPalette>() ?? light;

  /// The faint contact shadow under a card by day. None at night, where
  /// cards are lighter than the page and carry a hairline edge.
  List<BoxShadow> get tileShadow => shadow.a == 0
      ? const []
      : [
          BoxShadow(color: shadow, blurRadius: 2, offset: const Offset(0, 1)),
          BoxShadow(
            color: shadow.withValues(alpha: shadow.a * 0.6),
            blurRadius: 16,
            offset: const Offset(0, 6),
            spreadRadius: -6,
          ),
        ];

  /// The main action's fill: a faint sheen across the capsule.
  LinearGradient get actionGradient => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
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

/// The radii, from tight to soft: tags, cards, hero cards.
abstract final class Radii {
  static const tag = 8.0;
  static const card = 16.0;
  static const hero = 24.0;
}

/// The shape of a card drawn as a [Material]: rounded, with a hairline
/// edge at night (where there is no shadow to lift it).
ShapeBorder tileShape(BuildContext context, {double radius = Radii.card}) {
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

/// The round send button: a bright disc, flat grey when disabled.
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

/// Light theme: white cards on a cool light-grey page, ink controls.
ThemeData buildShelterTheme() => _build(Brightness.light);

/// Dark theme, for a dim basement: a black page that gives off no light,
/// graphite cards with hairline edges and white controls.
ThemeData buildShelterDarkTheme() => _build(Brightness.dark);

ThemeData _build(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final palette = dark ? ShelterPalette.dark : ShelterPalette.light;
  final scheme = dark
      ? const ColorScheme(
          brightness: Brightness.dark,
          primary: Color(0xFFF5F5F7),
          onPrimary: Colors.black,
          primaryContainer: Color(0xFF26272B),
          onPrimaryContainer: Colors.white,
          secondary: Color(0xFF8DB4FF),
          onSecondary: Color(0xFF001A40),
          secondaryContainer: Color(0xFF0E1B33),
          onSecondaryContainer: Color(0xFFBCD3FF),
          tertiary: Color(0xFFB69CFF),
          onTertiary: Color(0xFF1D0B55),
          tertiaryContainer: Color(0xFF1E1638),
          onTertiaryContainer: Color(0xFFE7DEFF),
          error: Color(0xFFFF8F85),
          onError: Color(0xFF4A0400),
          errorContainer: Color(0xFF5C1410),
          onErrorContainer: Color(0xFFFFDAD6),
          surface: Colors.black,
          onSurface: Color(0xFFF5F5F7),
          onSurfaceVariant: Color(0xFF9A9BA3),
          surfaceContainerLowest: Colors.black,
          surfaceContainerLow: Color(0xFF0C0D0F),
          surfaceContainer: Color(0xFF141518),
          surfaceContainerHigh: Color(0xFF1C1D21),
          surfaceContainerHighest: Color(0xFF26272B),
          outline: Color(0xFF70727B),
          outlineVariant: Color(0xFF2A2B30),
          inverseSurface: Color(0xFFF5F5F7),
          onInverseSurface: Color(0xFF0C0D10),
          inversePrimary: Color(0xFF0C0D10),
          surfaceTint: Colors.transparent,
          shadow: Colors.black,
          scrim: Colors.black,
        )
      : const ColorScheme(
          brightness: Brightness.light,
          primary: Color(0xFF0C0D10),
          onPrimary: Colors.white,
          primaryContainer: Color(0xFFE4E4E8),
          onPrimaryContainer: Color(0xFF0C0D10),
          secondary: Color(0xFF1D47C4),
          onSecondary: Colors.white,
          secondaryContainer: Color(0xFFE8EFFF),
          onSecondaryContainer: Color(0xFF0A3A8F),
          tertiary: Color(0xFF6B3FE0),
          onTertiary: Colors.white,
          tertiaryContainer: Color(0xFFF0EBFF),
          onTertiaryContainer: Color(0xFF2A0F73),
          error: Color(0xFFC4231B),
          onError: Colors.white,
          errorContainer: Color(0xFFFFE2DE),
          onErrorContainer: Color(0xFF410E0B),
          surface: Color(0xFFF2F2F4),
          onSurface: Color(0xFF0C0D10),
          onSurfaceVariant: Color(0xFF5C5E66),
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: Colors.white,
          surfaceContainer: Color(0xFFE9E9EC),
          surfaceContainerHigh: Color(0xFFE1E1E5),
          surfaceContainerHighest: Color(0xFFD6D6DB),
          outline: Color(0xFF7E8089),
          outlineVariant: Color(0xFFD6D6DB),
          inverseSurface: Color(0xFF16171A),
          onInverseSurface: Color(0xFFF5F5F7),
          inversePrimary: Color(0xFFF5F5F7),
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
    double height = 1.45,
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
    double tracking = -0.025,
  }) => (s ?? const TextStyle()).copyWith(
    fontFamily: displayFont,
    fontSize: size,
    fontWeight: weight,
    height: height,
    // Large type is set tight; the bigger, the tighter.
    letterSpacing: tracking * size,
    fontFeatures: legibleFeatures,
  );
  final textTheme = t.copyWith(
    displayLarge: display(
      t.displayLarge,
      72,
      height: 0.95,
      weight: FontWeight.w900,
      tracking: -0.045,
    ),
    displayMedium: display(
      t.displayMedium,
      56,
      height: 1,
      weight: FontWeight.w900,
      tracking: -0.04,
    ),
    displaySmall: display(
      t.displaySmall,
      40,
      height: 1.05,
      weight: FontWeight.w800,
      tracking: -0.035,
    ),
    headlineLarge: display(t.headlineLarge, 32, weight: FontWeight.w800),
    headlineMedium: display(t.headlineMedium, 26, height: 1.15),
    headlineSmall: display(t.headlineSmall, 22, height: 1.2, tracking: -0.02),
    titleLarge: text(
      t.titleLarge,
      19,
      height: 1.25,
      weight: FontWeight.w700,
      tracking: -0.15,
    ),
    titleMedium: text(
      t.titleMedium,
      16.5,
      height: 1.3,
      weight: FontWeight.w600,
    ),
    titleSmall: text(t.titleSmall, 14.5, height: 1.3, weight: FontWeight.w600),
    bodyLarge: text(t.bodyLarge, 17, height: 1.5),
    bodyMedium: text(t.bodyMedium, 15, height: 1.45),
    bodySmall: text(
      t.bodySmall,
      13.5,
      height: 1.4,
    ).copyWith(color: scheme.onSurfaceVariant),
    labelLarge: text(t.labelLarge, 15.5, height: 1.25, weight: FontWeight.w600),
    labelMedium: text(
      t.labelMedium,
      13.5,
      height: 1.25,
      weight: FontWeight.w600,
    ),
    labelSmall: text(
      t.labelSmall,
      12,
      height: 1.25,
      weight: FontWeight.w500,
      tracking: 0.1,
    ),
  );

  OutlineInputBorder field(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color, width: width),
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
      titleTextStyle: textTheme.headlineSmall?.copyWith(
        color: scheme.onSurface,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 66,
      indicatorColor: palette.actionContainer,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 26,
          color: states.contains(WidgetState.selected)
              ? scheme.onSurface
              : scheme.onSurfaceVariant,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return textTheme.labelMedium?.copyWith(
          fontSize: 12.5,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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
        borderRadius: BorderRadius.circular(Radii.card),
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
          palette.onAction.withValues(alpha: 0.08),
        ),
        textStyle: WidgetStatePropertyAll(
          textTheme.labelLarge?.copyWith(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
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
        // A filled grey capsule with an edge: clearly a button, quieter
        // than the bright one.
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
                : (dark ? const Color(0xFF3A3B41) : const Color(0xFFC9CAD0)),
            width: 1.5,
          ),
        ),
        shape: const WidgetStatePropertyAll(StadiumBorder()),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        foregroundColor: scheme.secondary,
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
      elevation: 0,
      shape: const StadiumBorder(),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: palette.card,
      side: BorderSide(color: scheme.outlineVariant),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.tag),
      ),
      labelStyle: textTheme.labelMedium?.copyWith(color: scheme.onSurface),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
        textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
        side: WidgetStatePropertyAll(
          BorderSide(color: dark ? scheme.outlineVariant : scheme.outline),
        ),
        // Revolut's switch: the chosen segment is the bright capsule.
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.action
              : palette.card,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.onAction
              : scheme.onSurface,
        ),
        iconColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.onAction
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
        (states) =>
            states.contains(WidgetState.selected) ? palette.onDone : null,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? palette.done : null,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: scheme.primary,
      linearTrackColor: palette.track,
      circularTrackColor: Colors.transparent,
      linearMinHeight: 6,
      borderRadius: BorderRadius.circular(3),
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: field(scheme.outline, 1.5),
      enabledBorder: field(scheme.outline, 1.5),
      focusedBorder: field(scheme.onSurface, 2.5),
      errorBorder: field(scheme.error, 1.5),
      focusedErrorBorder: field(scheme.error, 2.5),
      // Validation errors must be readable in full, also with large text.
      errorMaxLines: 4,
      hintMaxLines: 2,
    ),
    textSelectionTheme: TextSelectionThemeData(cursorColor: scheme.onSurface),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: textTheme.bodyMedium?.copyWith(
        color: scheme.onInverseSurface,
      ),
      actionTextColor: dark ? const Color(0xFF1D47C4) : const Color(0xFF8DB4FF),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: dark ? scheme.surfaceContainer : palette.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.hero),
        side: dark ? BorderSide(color: palette.hairline) : BorderSide.none,
      ),
      titleTextStyle: textTheme.headlineSmall?.copyWith(
        color: scheme.onSurface,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: scheme.outline,
      dragHandleSize: const Size(36, 4),
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(Radii.hero),
        ),
        side: dark ? BorderSide(color: palette.hairline) : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
    ),
    tooltipTheme: TooltipThemeData(
      textStyle: textTheme.bodySmall?.copyWith(color: scheme.onInverseSurface),
      decoration: BoxDecoration(
        color: scheme.inverseSurface,
        borderRadius: BorderRadius.circular(Radii.tag),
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
      'Geist',
    ], await rootBundle.loadString('assets/fonts/OFL-Geist.txt'));
  });
}
