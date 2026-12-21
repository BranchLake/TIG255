import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'reduced_motion.dart';

/// Three dots that pulse in turn, as when someone is typing: "the AI is
/// working on it". Decorative only: put a text next to them for screen
/// readers.
///
/// The animation runs only while the dots are on screen: it stops when
/// they are disposed, and a hidden tab ([TickerMode] off) mutes it. With
/// reduced motion the dots stand still.
class TypingDots extends StatefulWidget {
  const TypingDots({super.key, this.color, this.size = 7, this.gap = 4});

  /// Defaults to the theme's onSurfaceVariant.
  final Color? color;

  /// The diameter of one dot, in dp.
  final double size;

  /// The space between two dots, in dp.
  final double gap;

  /// One full round, in which each dot pulses once.
  static const period = Duration(milliseconds: 1200);

  @override
  State<TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: TypingDots.period,
  );
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = reduceMotion(context);
    if (_still) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 0–1: how far dot [i] is into its pulse at round position [t].
  static double _pulse(double t, int i) {
    // Each dot pulses during 40 % of the round, a fifth of a round apart.
    final local = (t - i * 0.2) % 1.0;
    if (local > 0.4) return 0;
    return math.sin(math.pi * local / 0.4);
  }

  @override
  Widget build(BuildContext context) {
    final color =
        widget.color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    Widget dot(int i, double pulse) => Padding(
      padding: EdgeInsetsDirectional.only(start: i == 0 ? 0 : widget.gap),
      child: Transform.scale(
        scale: 0.75 + 0.25 * pulse,
        child: Opacity(
          opacity: 0.35 + 0.65 * pulse,
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
      ),
    );
    return ExcludeSemantics(
      child: SizedBox(
        key: const ValueKey('typing-dots'),
        height: widget.size,
        child: _still
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [for (var i = 0; i < 3; i++) dot(i, 0.6)],
              )
            : AnimatedBuilder(
                animation: _controller,
                builder: (context, _) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < 3; i++)
                      dot(i, _pulse(_controller.value, i)),
                  ],
                ),
              ),
      ),
    );
  }
}
