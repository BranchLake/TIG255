import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'reduced_motion.dart';

/// An [IndexedStack] whose newly selected child fades and grows softly in
/// (the second half of Material's "fade through"; the old child leaves at
/// once).
///
/// Every child stays mounted, exactly as in [IndexedStack]: scroll
/// positions, typed text and open documents survive a switch. Hidden
/// children are not painted, take no taps or focus, and their animations
/// are paused ([TickerMode]).
///
/// With reduced motion the switch is instant.
class FadeThroughIndexedStack extends StatefulWidget {
  const FadeThroughIndexedStack({
    super.key,
    required this.index,
    required this.children,
    this.duration = defaultDuration,
  });

  /// The length of a tab switch.
  static const defaultDuration = Duration(milliseconds: 220);

  /// The scale the incoming child starts at.
  static const startScale = 0.96;

  final int index;
  final List<Widget> children;
  final Duration duration;

  @override
  State<FadeThroughIndexedStack> createState() =>
      _FadeThroughIndexedStackState();
}

class _FadeThroughIndexedStackState extends State<FadeThroughIndexedStack>
    with SingleTickerProviderStateMixin {
  // Starts settled: the first child shows without a fade.
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: widget.duration, value: 1);
  late final Animation<double> _opacity =
      CurvedAnimation(parent: _controller, curve: Motion.enter);
  late final Animation<double> _scale =
      Tween<double>(begin: FadeThroughIndexedStack.startScale, end: 1)
          .animate(_opacity);

  @override
  void didUpdateWidget(FadeThroughIndexedStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = widget.duration;
    if (widget.index == oldWidget.index) return;
    if (reduceMotion(context)) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Only the selected child is painted, so fading the whole stack fades
    // just that child. The wrappers are the same for every child and
    // never move, so no child loses its state.
    return FadeTransition(
      opacity: _opacity,
      child: ScaleTransition(
        scale: _scale,
        child: IndexedStack(
          index: widget.index,
          children: [
            for (var i = 0; i < widget.children.length; i++)
              TickerMode(
                enabled: i == widget.index,
                child: widget.children[i],
              ),
          ],
        ),
      ),
    );
  }
}
