import 'dart:ui' show FontFeature, lerpDouble;

import 'package:flutter/foundation.dart'
    show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

/// "Stigen" – the Shelter design system, round 2.
///
/// The idea: getting a shelter ready is a path you walk, one step at a
/// time. The guide is drawn as that path (see `design/path.dart`), and
/// everything is soft, chunky and tactile, like a good game controller:
/// you can feel what can be pressed.
///
/// Colour carries meaning, everywhere. The hues are the civil defence
/// emblem's own: an orange square and a blue triangle.
/// - **Orange** means "do this": the main action and the next step.
/// - **Blue** is the library: official sources, citations, the PDFs.
/// - **Violet** is AI: everything an AI wrote is violet and says so.
/// - **Green** is done.
///
/// Shape carries meaning too: **a thick bottom lip means you can press
/// it** (see [KeycapBorder]), and it sinks while pressed. Panels that only
/// inform are flat and tinted, without a lip.

/// The civil defence sign colours (the international emblem).
const shelterBlue = Color(0xFF1D4E9E);
const shelterOrange = Color(0xFFF39200);

/// The navy "night" ink: text in light mode, the hero card behind it.
const nightInk = Color(0xFF13203A);

/// Action orange: the main button and the next step on the path.
const actionOrange = Color(0xFFFF9B3D);

/// Font families bundled in assets/fonts (SIL OFL 1.1).
///
/// Atkinson Hyperlegible Next was drawn for readers with low vision:
/// every letter and digit is unmistakable, which is what a stressed
/// person in a dim basement needs. All numbers use it. Nunito Black is
/// the round, friendly voice of the headings.
const bodyFont = 'AtkinsonHyperlegibleNext';
const displayFont = 'Nunito';

/// The style for numbers that matter: progress counts and phase numbers.
/// Highly legible, with digits of equal width so counts don't jump.
TextStyle numeralStyle(
  BuildContext context, {
  double size = 32,
  Color? color,
}) => TextStyle(
  fontFamily: bodyFont,
  fontSize: size,
  fontWeight: FontWeight.w800,
  height: 1,
  color: color ?? Theme.of(context).colorScheme.onSurface,
  fontFeatures: const [FontFeature.tabularFigures()],
);

/// The app's own colours beyond [ColorScheme].
@immutable
class ShelterPalette extends ThemeExtension<ShelterPalette> {
  const ShelterPalette({
    required this.action,
    required this.onAction,
    required this.actionLip,
    required this.actionContainer,
    required this.onActionContainer,
    required this.cardEdge,
    required this.cardLip,
    required this.done,
    required this.onDone,
    required this.doneLip,
    required this.doneText,
    required this.doneContainer,
    required this.onDoneContainer,
    required this.citation,
    required this.onCitation,
    required this.citationEdge,
    required this.track,
    required this.night,
    required this.onNight,
    required this.onNightVariant,
    required this.nightTrack,
  });

  /// The main action ("do this"): orange with navy text.
  final Color action;
  final Color onAction;
  final Color actionLip;

  /// A quiet orange tint, e.g. the selected tab.
  final Color actionContainer;
  final Color onActionContainer;

  /// The border of a neutral pressable card, and its darker bottom lip.
  final Color cardEdge;
  final Color cardLip;

  /// Done: [done] fills medallions and checkboxes ([onDone] for icons on
  /// it), [doneText] is green text on the page background.
  final Color done;
  final Color onDone;
  final Color doneLip;
  final Color doneText;
  final Color doneContainer;
  final Color onDoneContainer;

  /// Source chips and quotes: the library's own blue.
  final Color citation;
  final Color onCitation;
  final Color citationEdge;

  /// The empty part of a progress bar or ring.
  final Color track;

  /// The hero card: the shelter at night, with a light inside.
  final Color night;
  final Color onNight;
  final Color onNightVariant;
  final Color nightTrack;

  static const light = ShelterPalette(
    action: actionOrange,
    onAction: nightInk,
    actionLip: Color(0xFFC9650A),
    actionContainer: Color(0xFFFFE6CC),
    onActionContainer: Color(0xFF4A2300),
    cardEdge: Color(0xFFC3CEDF),
    cardLip: Color(0xFF97A5BE),
    done: Color(0xFF22A05A),
    onDone: Colors.white,
    doneLip: Color(0xFF17783F),
    doneText: Color(0xFF157A43),
    doneContainer: Color(0xFFD9F4E2),
    onDoneContainer: Color(0xFF0A3D20),
    citation: Color(0xFFDDE8FF),
    onCitation: Color(0xFF0B2559),
    citationEdge: Color(0xFF5A7CC2),
    track: Color(0xFFDFE6F1),
    night: nightInk,
    onNight: Color(0xFFF3F6FB),
    onNightVariant: Color(0xFFB4C1D9),
    nightTrack: Color(0xFF2B3A5C),
  );

  static const dark = ShelterPalette(
    action: actionOrange,
    onAction: nightInk,
    actionLip: Color(0xFFA8540A),
    actionContainer: Color(0xFF4A2A0C),
    onActionContainer: Color(0xFFFFDDBD),
    cardEdge: Color(0xFF34446A),
    cardLip: Color(0xFF4A5D8A),
    done: Color(0xFF4CD483),
    onDone: Color(0xFF00391B),
    doneLip: Color(0xFF239356),
    doneText: Color(0xFF6EE39C),
    doneContainer: Color(0xFF133C29),
    onDoneContainer: Color(0xFFC6F4D8),
    citation: Color(0xFF1C2F5E),
    onCitation: Color(0xFFD3E0FF),
    citationEdge: Color(0xFF5D80C9),
    track: Color(0xFF24314F),
    night: Color(0xFF1A2950),
    onNight: Color(0xFFF3F6FB),
    onNightVariant: Color(0xFFB4C1D9),
    nightTrack: Color(0xFF34466F),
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
      action: l(action, other.action),
      onAction: l(onAction, other.onAction),
      actionLip: l(actionLip, other.actionLip),
      actionContainer: l(actionContainer, other.actionContainer),
      onActionContainer: l(onActionContainer, other.onActionContainer),
      cardEdge: l(cardEdge, other.cardEdge),
      cardLip: l(cardLip, other.cardLip),
      done: l(done, other.done),
      onDone: l(onDone, other.onDone),
      doneLip: l(doneLip, other.doneLip),
      doneText: l(doneText, other.doneText),
      doneContainer: l(doneContainer, other.doneContainer),
      onDoneContainer: l(onDoneContainer, other.onDoneContainer),
      citation: l(citation, other.citation),
      onCitation: l(onCitation, other.onCitation),
      citationEdge: l(citationEdge, other.citationEdge),
      track: l(track, other.track),
      night: l(night, other.night),
      onNight: l(onNight, other.onNight),
      onNightVariant: l(onNightVariant, other.onNightVariant),
      nightTrack: l(nightTrack, other.nightTrack),
    );
  }
}

/// A rounded rectangle with a thick "lip" along its bottom edge, like a
/// chunky game button. Used for everything that can be pressed; a pressed
/// button gets a thin lip, so it looks pushed in.
///
/// [side] draws an outline; the lip is painted in [lipColor], or in the
/// side's colour when that is null.
class KeycapBorder extends OutlinedBorder {
  const KeycapBorder({
    super.side = BorderSide.none,
    this.radius = 18,
    this.lip = 4,
    this.lipColor,
  });

  final double radius;
  final double lip;
  final Color? lipColor;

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
    final outer = _rrect(rect);
    final lipPaint = lipColor ?? side.color;
    if (lip > 0 && (lipColor != null || side.style != BorderStyle.none)) {
      // The lip follows the rounded bottom: the shape minus itself
      // shifted up by the lip.
      final body = _rrect(
        Rect.fromLTRB(rect.left, rect.top - lip, rect.right, rect.bottom - lip),
      );
      canvas.drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addRRect(outer),
          Path()..addRRect(body),
        ),
        Paint()..color = lipPaint,
      );
    }
    if (side.style != BorderStyle.none && side.width > 0) {
      canvas.drawRRect(outer.deflate(side.strokeInset), side.toPaint());
    }
  }

  @override
  ShapeBorder scale(double t) => KeycapBorder(
    side: side.scale(t),
    radius: radius * t,
    lip: lip * t,
    lipColor: lipColor,
  );

  @override
  KeycapBorder copyWith({
    BorderSide? side,
    double? radius,
    double? lip,
    Color? lipColor,
  }) => KeycapBorder(
    side: side ?? this.side,
    radius: radius ?? this.radius,
    lip: lip ?? this.lip,
    lipColor: lipColor ?? this.lipColor,
  );

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) {
    if (a is KeycapBorder) {
      return KeycapBorder(
        side: BorderSide.lerp(a.side, side, t),
        radius: lerpDouble(a.radius, radius, t)!,
        lip: lerpDouble(a.lip, lip, t)!,
        lipColor: Color.lerp(a.lipColor, lipColor, t),
      );
    }
    return super.lerpFrom(a, t);
  }

  @override
  bool operator ==(Object other) =>
      other is KeycapBorder &&
      other.side == side &&
      other.radius == radius &&
      other.lip == lip &&
      other.lipColor == lipColor;

  @override
  int get hashCode => Object.hash(side, radius, lip, lipColor);
}

/// The shape of a neutral pressable card: a soft outline in
/// [ShelterPalette.cardEdge] and a darker lip in [ShelterPalette.cardLip].
KeycapBorder keycapCard(
  BuildContext context, {
  double radius = 22,
  double lip = 5,
  bool pressed = false,
}) => KeycapBorder(
  side: BorderSide(color: ShelterPalette.of(context).cardEdge, width: 2),
  radius: radius,
  lip: pressed ? 1 : lip,
  lipColor: ShelterPalette.of(context).cardLip,
);

/// A chunky violet key for the main action that asks the AI (e.g.
/// "Bedöm med AI"): AI is violet everywhere.
ButtonStyle aiFilledButtonStyle(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  final dark = scheme.brightness == Brightness.dark;
  final lip = dark ? const Color(0xFF8C74E8) : const Color(0xFF4526A8);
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
    shape: WidgetStateProperty.resolveWith(
      (states) => KeycapBorder(
        radius: 18,
        lip: states.contains(WidgetState.disabled)
            ? 0
            : (states.contains(WidgetState.pressed) ? 1 : 5),
        lipColor: lip,
      ),
    ),
  );
}

/// The round send key: orange with a lip, flat and grey when disabled.
ButtonStyle roundActionStyle(BuildContext context, {double size = 58}) {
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
    shape: WidgetStateProperty.resolveWith(
      (states) => KeycapBorder(
        radius: size / 2,
        lip: states.contains(WidgetState.disabled)
            ? 0
            : (states.contains(WidgetState.pressed) ? 1 : 5),
        lipColor: palette.actionLip,
      ),
    ),
  );
}

/// Light theme: a misty daylight page with white cards.
ThemeData buildShelterTheme() => _build(Brightness.light);

/// Dark theme, for a dim basement: a deep night blue, never pure black,
/// with the colours dimmed just enough to stay readable.
ThemeData buildShelterDarkTheme() => _build(Brightness.dark);

ThemeData _build(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final palette = dark ? ShelterPalette.dark : ShelterPalette.light;
  final scheme = dark
      ? const ColorScheme(
          brightness: Brightness.dark,
          primary: Color(0xFFFFB46E),
          onPrimary: Color(0xFF2E1600),
          primaryContainer: Color(0xFF4A2A0C),
          onPrimaryContainer: Color(0xFFFFDDBD),
          secondary: Color(0xFF9DBBFF),
          onSecondary: Color(0xFF062259),
          secondaryContainer: Color(0xFF1C2F5E),
          onSecondaryContainer: Color(0xFFD3E0FF),
          tertiary: Color(0xFFC7B6FF),
          onTertiary: Color(0xFF2A1470),
          tertiaryContainer: Color(0xFF2E2366),
          onTertiaryContainer: Color(0xFFE8E0FF),
          error: Color(0xFFFFB4AB),
          onError: Color(0xFF690005),
          errorContainer: Color(0xFF93000A),
          onErrorContainer: Color(0xFFFFDAD6),
          surface: Color(0xFF0D1526),
          onSurface: Color(0xFFEAF0FA),
          onSurfaceVariant: Color(0xFFA9B6CC),
          surfaceContainerLowest: Color(0xFF0A1120),
          surfaceContainerLow: Color(0xFF151F36),
          surfaceContainer: Color(0xFF18233C),
          surfaceContainerHigh: Color(0xFF1F2B47),
          surfaceContainerHighest: Color(0xFF273452),
          outline: Color(0xFF7685A0),
          outlineVariant: Color(0xFF2E3D5C),
          inverseSurface: Color(0xFFEAF0FA),
          onInverseSurface: nightInk,
          inversePrimary: Color(0xFF9A4A00),
          surfaceTint: Colors.transparent,
          shadow: Colors.black,
          scrim: Colors.black,
        )
      : const ColorScheme(
          brightness: Brightness.light,
          primary: Color(0xFFA34600),
          onPrimary: Colors.white,
          primaryContainer: Color(0xFFFFE6CC),
          onPrimaryContainer: Color(0xFF4A2300),
          secondary: shelterBlue,
          onSecondary: Colors.white,
          secondaryContainer: Color(0xFFDDE8FF),
          onSecondaryContainer: Color(0xFF0B2559),
          tertiary: Color(0xFF6A45E0),
          onTertiary: Colors.white,
          tertiaryContainer: Color(0xFFEEE8FF),
          onTertiaryContainer: Color(0xFF24105E),
          error: Color(0xFFB3261E),
          onError: Colors.white,
          errorContainer: Color(0xFFFFDAD6),
          onErrorContainer: Color(0xFF410E0B),
          surface: Color(0xFFF3F6FB),
          onSurface: nightInk,
          onSurfaceVariant: Color(0xFF4A5873),
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: Colors.white,
          surfaceContainer: Color(0xFFE7EDF6),
          surfaceContainerHigh: Color(0xFFDCE4F0),
          surfaceContainerHighest: Color(0xFFD1DBEA),
          outline: Color(0xFF6F7D97),
          outlineVariant: Color(0xFFC9D3E3),
          inverseSurface: nightInk,
          onInverseSurface: Color(0xFFF3F6FB),
          inversePrimary: actionOrange,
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
  TextStyle display(
    TextStyle? s,
    double size, {
    double height = 1.1,
    FontWeight weight = FontWeight.w900,
  }) => (s ?? const TextStyle()).copyWith(
    fontFamily: displayFont,
    fontSize: size,
    fontWeight: weight,
    height: height,
    letterSpacing: -0.2,
  );
  final textTheme = t.copyWith(
    displayLarge: display(t.displayLarge, 64, height: 1),
    displayMedium: display(t.displayMedium, 52, height: 1),
    displaySmall: display(t.displaySmall, 40, height: 1.05),
    headlineLarge: display(t.headlineLarge, 34),
    headlineMedium: display(t.headlineMedium, 30),
    headlineSmall: display(t.headlineSmall, 26, height: 1.15),
    titleLarge: display(t.titleLarge, 22, height: 1.2, weight: FontWeight.w800),
    titleMedium: t.titleMedium?.copyWith(
      fontSize: 18,
      fontWeight: FontWeight.w700,
      height: 1.3,
      letterSpacing: 0,
    ),
    titleSmall: t.titleSmall?.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      height: 1.3,
      letterSpacing: 0,
    ),
    bodyLarge: t.bodyLarge?.copyWith(
      fontSize: 17,
      height: 1.45,
      letterSpacing: 0,
    ),
    bodyMedium: t.bodyMedium?.copyWith(
      fontSize: 15,
      height: 1.45,
      letterSpacing: 0,
    ),
    bodySmall: t.bodySmall?.copyWith(
      fontSize: 13.5,
      height: 1.4,
      letterSpacing: 0,
      color: scheme.onSurfaceVariant,
    ),
    labelLarge: t.labelLarge?.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
    ),
    labelMedium: t.labelMedium?.copyWith(
      fontSize: 13.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
    ),
    labelSmall: t.labelSmall?.copyWith(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.1,
    ),
  );

  final edge = BorderSide(color: palette.cardEdge, width: 2);
  WidgetStateProperty<OutlinedBorder> chunky(
    double radius,
    double lip, {
    BorderSide side = BorderSide.none,
    Color? lipColor,
  }) => WidgetStateProperty.resolveWith((states) {
    final disabled = states.contains(WidgetState.disabled);
    return KeycapBorder(
      side: disabled && side.style != BorderStyle.none
          ? BorderSide(color: scheme.outlineVariant, width: 2)
          : side,
      radius: radius,
      lip: disabled ? 0 : (states.contains(WidgetState.pressed) ? 1 : lip),
      lipColor: lipColor,
    );
  });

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
      backgroundColor: scheme.surfaceContainerLowest,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 76,
      indicatorColor: palette.actionContainer,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: palette.action, width: 2),
      ),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 27,
          color: states.contains(WidgetState.selected)
              ? palette.onActionContainer
              : scheme.onSurfaceVariant,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return textTheme.labelMedium?.copyWith(
          fontSize: 13.5,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
        );
      }),
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainerLow,
      elevation: 0,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: scheme.outlineVariant, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size.fromHeight(58)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.fromLTRB(22, 12, 22, 14),
        ),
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
        overlayColor: WidgetStatePropertyAll(nightInk.withValues(alpha: 0.08)),
        textStyle: WidgetStatePropertyAll(
          textTheme.labelLarge?.copyWith(
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        iconSize: const WidgetStatePropertyAll(22),
        elevation: const WidgetStatePropertyAll(0),
        shape: chunky(18, 5, lipColor: palette.actionLip),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size.fromHeight(54)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.fromLTRB(18, 10, 18, 12),
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? Colors.transparent
              : scheme.surfaceContainerLow,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? scheme.onSurfaceVariant
              : scheme.onSurface,
        ),
        textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
        iconSize: const WidgetStatePropertyAll(22),
        side: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? BorderSide(color: scheme.outlineVariant, width: 2)
              : edge,
        ),
        shape: chunky(16, 4, side: edge, lipColor: palette.cardLip),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        foregroundColor: dark ? scheme.secondary : shelterBlue,
        textStyle: textTheme.labelLarge?.copyWith(
          decoration: TextDecoration.underline,
          decorationThickness: 2,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: palette.action,
      foregroundColor: palette.onAction,
      elevation: 0,
      shape: KeycapBorder(lipColor: palette.actionLip, lip: 5),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      side: BorderSide(color: scheme.outline),
      shape: const StadiumBorder(),
      labelStyle: textTheme.labelMedium?.copyWith(color: scheme.onSurface),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
        textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
        side: WidgetStatePropertyAll(edge),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.actionContainer
              : scheme.surfaceContainerLow,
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
      side: BorderSide(color: scheme.outline, width: 2.5),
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
      linearMinHeight: 10,
      borderRadius: BorderRadius.circular(5),
    ),
    listTileTheme: ListTileThemeData(
      minVerticalPadding: 12,
      titleTextStyle: textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
      subtitleTextStyle: textTheme.bodyMedium?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
      leadingAndTrailingTextStyle: textTheme.bodyMedium?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
      iconColor: scheme.onSurface,
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: scheme.outline, width: 2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: scheme.outline, width: 2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: scheme.secondary, width: 3),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: scheme.error, width: 2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: scheme.error, width: 3),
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
      actionTextColor: dark ? const Color(0xFF9A4A00) : actionOrange,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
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
        borderRadius: BorderRadius.circular(10),
      ),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
  );
}

/// Shows the bundled fonts' licences on Flutter's licence page.
void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final (name, file) in [
      (
        'Atkinson Hyperlegible Next',
        'assets/fonts/OFL-AtkinsonHyperlegibleNext.txt',
      ),
      ('Nunito', 'assets/fonts/OFL-Nunito.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([
        name,
      ], await rootBundle.loadString(file));
    }
  });
}
