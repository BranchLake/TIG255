import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'reduced_motion.dart';

/// The timing of content that arrives on screen: a chat turn, an answer,
/// an error or a banner. It fades in and slides up [offset] dp.
abstract final class RevealMotion {
  static const duration = Duration(milliseconds: 250);

  /// How far, in dp, new content slides up into place.
  static const double offset = 12;
}

/// Fades [child] with [animation] and, while it comes in, slides it up
/// [offset] dp. Leaving content only fades, so a swap does not jiggle.
class _FadeSlide extends StatefulWidget {
  const _FadeSlide({
    required this.animation,
    required this.child,
    this.offset = RevealMotion.offset,
  });

  final Animation<double> animation;
  final double offset;
  final Widget child;

  @override
  State<_FadeSlide> createState() => _FadeSlideState();
}

class _FadeSlideState extends State<_FadeSlide> {
  late CurvedAnimation _curved = _curve();

  CurvedAnimation _curve() => CurvedAnimation(
    parent: widget.animation,
    curve: Motion.enter,
    reverseCurve: Motion.exit,
  );

  @override
  void didUpdateWidget(_FadeSlide oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      _curved.dispose();
      _curved = _curve();
    }
  }

  @override
  void dispose() {
    _curved.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final animation = widget.animation;
    return FadeTransition(
      opacity: _curved,
      child: AnimatedBuilder(
        animation: _curved,
        builder: (context, child) {
          final dy = animation.status == AnimationStatus.reverse
              ? 0.0
              : widget.offset * (1 - _curved.value);
          return Transform.translate(offset: Offset(0, dy), child: child);
        },
        child: widget.child,
      ),
    );
  }
}

/// Lays out an [AnimatedSwitcher]: the new child decides the size, and
/// the old ones fade out on top of it without taking space or taps.
Widget _topLayout(Widget? current, List<Widget> previous) => Stack(
  alignment: AlignmentDirectional.topStart,
  fit: StackFit.passthrough,
  children: [
    for (final p in previous)
      Positioned(left: 0, right: 0, top: 0, child: IgnorePointer(child: p)),
    ?current,
  ],
);

/// Shows or hides a section, such as a banner: its height grows or
/// shrinks ([AnimatedSize]) while it fades, about 250 ms. A change of
/// size while it is shown also animates.
///
/// No animation on the first build, and none with reduced motion. Use it
/// in a vertical layout with a bounded width.
class Reveal extends StatelessWidget {
  const Reveal({
    super.key,
    required this.visible,
    required this.child,
    this.duration = RevealMotion.duration,
  });

  final bool visible;
  final Widget child;
  final Duration duration;

  static const _hidden = SizedBox(
    key: ValueKey('reveal-hidden'),
    width: double.infinity,
    height: 0,
  );

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return visible ? child : _hidden;
    return AnimatedSize(
      duration: duration,
      curve: Motion.enter,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: duration,
        layoutBuilder: _topLayout,
        transitionBuilder: (child, animation) =>
            FadeTransition(opacity: animation, child: child),
        child: visible
            ? KeyedSubtree(key: const ValueKey('reveal-shown'), child: child)
            : _hidden,
      ),
    );
  }
}

/// Swaps its [child] with a cross-fade, the new one sliding up a little,
/// about 250 ms. Give each state of the child its own key: only a new key
/// animates. The first build does not animate, and nothing does with
/// reduced motion.
class RevealSwitcher extends StatelessWidget {
  const RevealSwitcher({
    super.key,
    required this.child,
    this.duration = RevealMotion.duration,
  });

  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return child;
    return AnimatedSwitcher(
      duration: duration,
      layoutBuilder: _topLayout,
      transitionBuilder: (child, animation) =>
          _FadeSlide(animation: animation, child: child),
      child: child,
    );
  }
}

/// Fades [child] in and slides it up a little when it is first built, if
/// [animate] is true; about 250 ms. Later rebuilds never animate it again,
/// and with reduced motion it is shown at once.
///
/// A list that rebuilds its items lazily should pass [animate] true only
/// the first time an item is shown, so scrolling back does not replay it.
class EntranceReveal extends StatefulWidget {
  const EntranceReveal({
    super.key,
    required this.child,
    this.animate = true,
    this.duration = RevealMotion.duration,
    this.offset = RevealMotion.offset,
  });

  final Widget child;
  final bool animate;
  final Duration duration;
  final double offset;

  @override
  State<EntranceReveal> createState() => _EntranceRevealState();
}

class _EntranceRevealState extends State<EntranceReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: widget.animate ? 0 : 1,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (_controller.isCompleted) return;
    if (reduceMotion(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _FadeSlide(
    animation: _controller,
    offset: widget.offset,
    child: widget.child,
  );
}
