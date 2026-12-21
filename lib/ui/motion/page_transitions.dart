import 'package:material_ui/material_ui.dart';

import 'reduced_motion.dart';

/// The app's route transition on Android, set once in the theme
/// (`pageTransitionsTheme`), so every `MaterialPageRoute` uses it.
///
/// It is Flutter's own Material 3 transition for Android: the new page
/// fades and slides in from the side while the old one fades back
/// ("fade forwards", as in Android 16). During Android's predictive back
/// gesture the page follows the finger instead. Only the length is ours:
/// [duration] is a little shorter and calmer than Flutter's 450 ms.
///
/// With reduced motion (Android: "Ta bort animationer") the length is
/// zero, so pushing and popping are instant. A back gesture still follows
/// the finger, as that is direct manipulation, not an animation.
class ShelterPageTransitionsBuilder
    extends PredictiveBackPageTransitionsBuilder {
  const ShelterPageTransitionsBuilder();

  /// How long a push or a pop takes.
  static const duration = Duration(milliseconds: 300);

  /// Read from the phone's setting, which is also what
  /// `MediaQuery.disableAnimations` reports in the app. A route reads its
  /// length once, when it is pushed, without a `BuildContext`.
  static bool get _phoneReducesMotion => WidgetsBinding
      .instance.platformDispatcher.accessibilityFeatures.disableAnimations;

  @override
  Duration get transitionDuration =>
      _phoneReducesMotion ? Duration.zero : duration;

  @override
  Duration get reverseTransitionDuration => transitionDuration;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // Reduced motion set only for this subtree (a `MediaQuery` above the
    // app, as in tests): jump to the end of each transition at once.
    if (reduceMotion(context) && !route.popGestureInProgress) {
      animation = _SnappedAnimation(animation);
      secondaryAnimation = _SnappedAnimation(secondaryAnimation);
    }
    return super.buildTransitions(
        route, context, animation, secondaryAnimation, child);
  }
}

/// [parent] without its in-between values: 1 as soon as it runs forward,
/// 0 as soon as it runs back.
class _SnappedAnimation extends Animation<double>
    with AnimationWithParentMixin<double> {
  _SnappedAnimation(this.parent);

  @override
  final Animation<double> parent;

  @override
  double get value => parent.status.isForwardOrCompleted ? 1 : 0;
}

/// The [PageTransitionsTheme] for [ThemeData.pageTransitionsTheme]:
/// [ShelterPageTransitionsBuilder] on Android, Flutter's defaults on the
/// other platforms.
final shelterPageTransitionsTheme = PageTransitionsTheme(
  builders: {
    ...const PageTransitionsTheme().builders,
    TargetPlatform.android: const ShelterPageTransitionsBuilder(),
  },
);
