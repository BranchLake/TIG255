import 'package:material_ui/material_ui.dart';

/// The shared durations and curves of the app's motion. Keep every
/// animation on these, so the app moves with one rhythm.
abstract final class Motion {
  /// A tick: the checkbox pop and the title's strikethrough and colour.
  static const tick = Duration(milliseconds: 200);

  /// A changing count, such as "2 av 5".
  static const count = Duration(milliseconds: 200);

  /// A progress bar moving to its new value.
  static const progress = Duration(milliseconds: 350);

  /// The phase-complete badge.
  static const celebrate = Duration(milliseconds: 400);

  /// Things that arrive or fill up: decelerate into place.
  static const Curve enter = Curves.easeOutCubic;

  /// Things that leave: accelerate away.
  static const Curve exit = Curves.easeInCubic;

  /// A badge that pops in with a small overshoot.
  static const Curve pop = Curves.easeOutBack;
}
