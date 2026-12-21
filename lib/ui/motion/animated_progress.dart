import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'reduced_motion.dart';

/// A [LinearProgressIndicator] that glides to a new [value] instead of
/// jumping (about 350 ms, decelerating). It starts at its first value
/// without animating, so opening a screen shows the progress at once.
///
/// A null [value] shows the normal indeterminate bar. With reduced motion
/// the bar changes at once. Colours come from the theme unless given.
class AnimatedProgressBar extends StatelessWidget {
  const AnimatedProgressBar({
    super.key,
    required this.value,
    this.minHeight,
    this.borderRadius,
    this.color,
    this.backgroundColor,
    this.semanticsLabel,
    this.semanticsValue,
  });

  /// From 0 to 1, or null for an indeterminate bar.
  final double? value;
  final double? minHeight;
  final BorderRadiusGeometry? borderRadius;
  final Color? color;
  final Color? backgroundColor;
  final String? semanticsLabel;
  final String? semanticsValue;

  LinearProgressIndicator _bar(double? v) => LinearProgressIndicator(
    value: v,
    minHeight: minHeight,
    borderRadius: borderRadius,
    color: color,
    backgroundColor: backgroundColor,
    semanticsLabel: semanticsLabel,
    semanticsValue: semanticsValue,
  );

  @override
  Widget build(BuildContext context) {
    final target = value;
    if (target == null) return _bar(null);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: target.clamp(0.0, 1.0)),
      duration: motionDuration(context, Motion.progress),
      curve: Motion.enter,
      builder: (context, v, _) => _bar(v),
    );
  }
}

/// A short text, such as "2 av 5", that cross-fades and slides up a
/// little when it changes. Instant with reduced motion.
class AnimatedCountText extends StatelessWidget {
  const AnimatedCountText(
    this.text, {
    super.key,
    this.style,
    this.alignment = AlignmentDirectional.centerStart,
  });

  final String text;
  final TextStyle? style;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final label = Text(text, key: ValueKey(text), style: style);
    if (reduceMotion(context)) return label;
    return AnimatedSwitcher(
      duration: Motion.count,
      switchInCurve: Motion.enter,
      switchOutCurve: Motion.exit,
      layoutBuilder: (current, previous) =>
          Stack(alignment: alignment, children: [...previous, ?current]),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.35),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: label,
    );
  }
}
