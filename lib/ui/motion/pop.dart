import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'reduced_motion.dart';

/// Gives [child] a quick scale pop (up about 20 %, then back) each time
/// [active] turns true, e.g. a checkbox being ticked. Turning false does
/// nothing. No pop on the first build, and none with reduced motion.
class PopOnActivate extends StatefulWidget {
  const PopOnActivate({
    super.key,
    required this.active,
    required this.child,
    this.peak = 1.2,
  });

  final bool active;
  final Widget child;

  /// The largest scale during the pop.
  final double peak;

  @override
  State<PopOnActivate> createState() => _PopOnActivateState();
}

class _PopOnActivateState extends State<PopOnActivate>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Motion.tick,
  );
  late Animation<double> _scale = _buildScale();
  bool _reduce = false;

  Animation<double> _buildScale() => TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: widget.peak,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 40,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: widget.peak,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeIn)),
      weight: 60,
    ),
  ]).animate(_controller);

  @override
  void didUpdateWidget(PopOnActivate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.peak != widget.peak) _scale = _buildScale();
    if (widget.active && !oldWidget.active && !_reduce) {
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
    _reduce = reduceMotion(context);
    return ScaleTransition(scale: _scale, child: widget.child);
  }
}
