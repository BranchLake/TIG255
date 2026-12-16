import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Motion that confirms progress: quick and springy, or none at all when
/// the system asks for reduced motion.
Duration progressDuration(BuildContext context) =>
    (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
    ? Duration.zero
    : const Duration(milliseconds: 600);

/// A fat, rounded progress bar with a highlight along its top, like a
/// game's XP bar. Real progress only: [value] is done / total.
class ProgressPill extends StatelessWidget {
  const ProgressPill({
    super.key,
    required this.value,
    this.height = 14,
    this.color,
    this.track,
  });

  /// 0–1.
  final double value;
  final double height;

  /// Defaults to the done green and the page's track colour.
  final Color? color;
  final Color? track;

  @override
  Widget build(BuildContext context) {
    final palette = ShelterPalette.of(context);
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: value.clamp(0, 1).toDouble()),
        duration: progressDuration(context),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => CustomPaint(
          size: Size(double.infinity, height),
          painter: _PillPainter(
            value: v,
            color: color ?? palette.done,
            track: track ?? palette.track,
          ),
        ),
      ),
    );
  }
}

class _PillPainter extends CustomPainter {
  const _PillPainter({
    required this.value,
    required this.color,
    required this.track,
  });

  final double value;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, r),
      Paint()..color = track,
    );
    if (value <= 0) return;
    final w = math.max(size.height, size.width * value);
    final fill = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, w, size.height),
      r,
    );
    canvas.drawRRect(fill, Paint()..color = color);
    // The highlight: a short rounded line inside the top of the fill.
    if (w > size.height * 1.6) {
      final h = size.height * 0.22;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            size.height * 0.45,
            size.height * 0.2,
            w - size.height * 0.9,
            h,
          ),
          Radius.circular(h / 2),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.35),
      );
    }
  }

  @override
  bool shouldRepaint(_PillPainter old) =>
      old.value != value || old.color != color || old.track != track;
}

/// A soft, thick ring with rounded ends, filled clockwise from the top.
/// [child] sits in the middle.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    required this.size,
    this.stroke = 8,
    this.color,
    this.track,
    this.child,
  });

  final double value;
  final double size;
  final double stroke;
  final Color? color;
  final Color? track;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final palette = ShelterPalette.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value.clamp(0, 1).toDouble()),
      duration: progressDuration(context),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => CustomPaint(
        painter: _RingPainter(
          value: v,
          stroke: stroke,
          color: color ?? palette.done,
          track: track ?? palette.track,
        ),
        child: SizedBox.square(
          dimension: size,
          child: Center(child: child),
        ),
      ),
      child: child,
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.value,
    required this.stroke,
    required this.color,
    required this.track,
  });

  final double value;
  final double stroke;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, p..color = track);
    if (value > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * value,
        false,
        p..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value ||
      old.color != color ||
      old.track != track ||
      old.stroke != stroke;
}

/// The whole guide as splits, one segment per phase, each as wide as its
/// number of steps: you see at a glance where the work is left.
class PhaseSegments extends StatelessWidget {
  const PhaseSegments({
    super.key,
    required this.segments,
    this.height = 12,
    this.color,
    this.track,
  });

  /// (done, total) per phase, in order.
  final List<(int, int)> segments;
  final double height;
  final Color? color;
  final Color? track;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Row(
        children: [
          for (var i = 0; i < segments.length; i++) ...[
            if (i > 0) const SizedBox(width: 5),
            Expanded(
              flex: math.max(1, segments[i].$2),
              child: ProgressPill(
                value: segments[i].$2 == 0
                    ? 0
                    : segments[i].$1 / segments[i].$2,
                height: height,
                color: color,
                track: track,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
