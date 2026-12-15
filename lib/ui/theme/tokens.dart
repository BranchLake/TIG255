import 'package:material_ui/material_ui.dart';

/// Design tokens for Skyddsrum 48h.
///
/// The palette comes from the civil defence sign (a blue triangle on an
/// orange square) and from the place the app is used in: a concrete
/// basement, often dim. Surfaces are cool concrete greys, text is a blue
/// ink, actions are civil defence blue, and the signal orange is kept for
/// one job: showing progress (the band under the top bar and the step
/// meter). AI content is violet, so it never looks like library text.
///
/// Every text/background pair below meets WCAG AA (4.5:1) in its theme;
/// outlines meet 3:1 against the background.
abstract final class ShelterPalette {
  /// "Skyddsblå": the blue of the civil defence sign.
  static const blue = Color(0xFF1D4E9E);

  /// "Signalorange": the orange of the civil defence sign.
  static const orange = Color(0xFFF39200);

  // ---- Light ("dagsljus")
  static const ink = Color(0xFF172131);
  static const inkMuted = Color(0xFF4A5565);
  static const concrete = Color(0xFFEEF0EF);
  static const paper = Color(0xFFFFFFFF);
  static const rule = Color(0xFF7A8494);
  static const ruleSoft = Color(0xFFCDD3DA);

  // ---- Dark ("källarläge"): low glare for a dim basement.
  static const night = Color(0xFF0E141C);
  static const nightInk = Color(0xFFE4E9F0);
  static const nightInkMuted = Color(0xFF9AA5B4);
  static const nightBlue = Color(0xFFA9C7FF);
  static const nightOrange = Color(0xFFFFA733);
  static const nightRule = Color(0xFF76808E);
  static const nightRuleSoft = Color(0xFF2E3846);
}

/// Spacing scale, in logical pixels.
abstract final class Space {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// The padding around a screen's content.
  static const page = EdgeInsets.all(l);
}

/// Corner radii. They follow the hierarchy: small marks are nearly square,
/// controls and cards are softer, sheets the softest.
abstract final class Radii {
  static const double mark = 2;
  static const double chip = 8;
  static const double control = 12;
  static const double card = 14;
  static const double sheet = 24;
}

/// Touch target sizes.
abstract final class Targets {
  /// Material minimum: every tappable thing is at least this tall.
  static const double min = 48;

  /// The main action of a screen.
  static const double primary = 56;
}

/// Colors that ColorScheme has no slot for.
@immutable
class ShelterColors extends ThemeExtension<ShelterColors> {
  const ShelterColors({
    required this.signal,
    required this.onSignal,
    required this.success,
    required this.successContainer,
    required this.onSuccessContainer,
  });

  /// The civil defence orange: progress only (band and step meter).
  final Color signal;
  final Color onSignal;

  /// A ticked step.
  final Color success;
  final Color successContainer;
  final Color onSuccessContainer;

  static const light = ShelterColors(
    signal: ShelterPalette.orange,
    onSignal: ShelterPalette.ink,
    success: Color(0xFF1F6B43),
    successContainer: Color(0xFFDDF0E4),
    onSuccessContainer: Color(0xFF0B3520),
  );

  static const dark = ShelterColors(
    signal: ShelterPalette.nightOrange,
    onSignal: ShelterPalette.night,
    success: Color(0xFF7BD3A0),
    successContainer: Color(0xFF16422B),
    onSuccessContainer: Color(0xFFCDEFD9),
  );

  /// The tokens of the current theme (light if none is set).
  static ShelterColors of(BuildContext context) =>
      Theme.of(context).extension<ShelterColors>() ?? light;

  @override
  ShelterColors copyWith({
    Color? signal,
    Color? onSignal,
    Color? success,
    Color? successContainer,
    Color? onSuccessContainer,
  }) =>
      ShelterColors(
        signal: signal ?? this.signal,
        onSignal: onSignal ?? this.onSignal,
        success: success ?? this.success,
        successContainer: successContainer ?? this.successContainer,
        onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
      );

  @override
  ShelterColors lerp(ShelterColors? other, double t) {
    if (other == null) return this;
    return ShelterColors(
      signal: Color.lerp(signal, other.signal, t)!,
      onSignal: Color.lerp(onSignal, other.onSignal, t)!,
      success: Color.lerp(success, other.success, t)!,
      successContainer:
          Color.lerp(successContainer, other.successContainer, t)!,
      onSuccessContainer:
          Color.lerp(onSuccessContainer, other.onSuccessContainer, t)!,
    );
  }
}
