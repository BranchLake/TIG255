import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The kinds of haptic feedback the app uses, from lightest to strongest.
enum HapticKind { selection, light, medium }

/// A thin wrapper around [HapticFeedback], so tests can turn haptics off
/// or record them.
///
/// Scale the haptic to the event: [selection] for a tick, [medium] for a
/// finished phase. Haptics follow the phone's own vibration setting and
/// are not affected by reduced motion.
abstract final class Haptics {
  /// False turns every haptic off.
  static bool enabled = true;

  /// When set, haptics are passed here instead of to the phone.
  @visibleForTesting
  static void Function(HapticKind kind)? debugOnHaptic;

  /// The lightest tick, for a choice such as ticking a step.
  static void selection() => _fire(HapticKind.selection);

  /// A light tap.
  static void light() => _fire(HapticKind.light);

  /// A firmer tap, for a moment that matters, such as a finished phase.
  static void medium() => _fire(HapticKind.medium);

  static void _fire(HapticKind kind) {
    if (!enabled) return;
    final hook = debugOnHaptic;
    if (hook != null) {
      hook(kind);
      return;
    }
    switch (kind) {
      case HapticKind.selection:
        HapticFeedback.selectionClick();
      case HapticKind.light:
        HapticFeedback.lightImpact();
      case HapticKind.medium:
        HapticFeedback.mediumImpact();
    }
  }
}
