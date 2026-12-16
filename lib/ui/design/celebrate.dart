import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// The tick moment: when [active] turns true, [child] gives a small
/// springy bounce and a ring of confetti bursts from [origin]. Short and
/// quiet, and only in answer to the person's own tap. Nothing moves when
/// the system asks for reduced motion.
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
    final colors = [palette.done, actionOrange, shelterBlue, palette.done];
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

  static const _count = 16;

  @override
  void paint(Canvas canvas, Size size) {
    final c = origin.alongSize(size);
    final ease = Curves.easeOutCubic.transform(t);
    final fade = (1 - Curves.easeIn.transform(t)).clamp(0.0, 1.0);
    for (var i = 0; i < _count; i++) {
      final angle = (i / _count) * math.pi * 2 + (i.isEven ? 0.15 : -0.1);
      final reach = (i % 3 == 0 ? 74.0 : (i % 3 == 1 ? 58.0 : 44.0));
      final d = reach * ease;
      final p = c + Offset(math.cos(angle) * d, math.sin(angle) * d);
      final paint = Paint()
        ..color = colors[i % colors.length].withValues(alpha: fade);
      final s = (i % 3 == 0 ? 7.0 : 5.0) * (1 - 0.3 * t);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(angle + t * 3);
      if (i % 2 == 0) {
        canvas.drawCircle(Offset.zero, s / 2 + 1, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: s * 1.8, height: s),
            Radius.circular(s / 2),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}
