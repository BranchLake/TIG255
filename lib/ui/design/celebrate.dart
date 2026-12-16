import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// The tick moment: when [active] turns true, [child] gives a small
/// swell and two green rings ripple out from [origin], like a ring that
/// just closed. Short and quiet, and only in answer to the person's own
/// tap. Nothing moves when the system asks for reduced motion.
class CelebrationBurst extends StatefulWidget {
  const CelebrationBurst({
    super.key,
    required this.active,
    required this.child,
    this.origin = Alignment.center,
  });

  final bool active;
  final Widget child;

  /// Where in [child] the burst starts, e.g. over its checkbox.
  final Alignment origin;

  @override
  State<CelebrationBurst> createState() => _CelebrationBurstState();
}

class _CelebrationBurstState extends State<CelebrationBurst>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  );

  @override
  void didUpdateWidget(CelebrationBurst old) {
    super.didUpdateWidget(old);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.active && !old.active && !reduce) {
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
    final palette = ShelterPalette.of(context);
    final colors = [palette.done, palette.doneGlow];
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = _controller.value;
        final running = _controller.isAnimating;
        // A quick swell and settle.
        final scale = running ? 1 + 0.05 * math.sin(math.pi * t) : 1.0;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Transform.scale(scale: scale, child: child),
            if (running)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _BurstPainter(
                      t: t,
                      origin: widget.origin,
                      colors: colors,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
      child: widget.child,
    );
  }
}

class _BurstPainter extends CustomPainter {
  const _BurstPainter({
    required this.t,
    required this.origin,
    required this.colors,
  });

  final double t;
  final Alignment origin;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final c = origin.alongSize(size);
    // Two rings, the second a beat behind the first.
    for (var i = 0; i < 2; i++) {
      final local = ((t - i * 0.18) / 0.82).clamp(0.0, 1.0);
      if (local <= 0) continue;
      final ease = Curves.easeOutCubic.transform(local);
      final fade = 1 - Curves.easeIn.transform(local);
      canvas.drawCircle(
        c,
        18 + 46 * ease,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6 * (1 - 0.6 * ease)
          ..color = colors[i % colors.length].withValues(alpha: 0.7 * fade),
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}
