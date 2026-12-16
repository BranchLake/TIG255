import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Motion that confirms progress: smooth and short, or none at all when
/// the system asks for reduced motion.
Duration progressDuration(BuildContext context) =>
    (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
    ? Duration.zero
    : const Duration(milliseconds: 600);

/// A slim, rounded progress bar. Real progress only: [value] is
/// done / total.
class ProgressPill extends StatelessWidget {
  const ProgressPill({
    super.key,
    required this.value,
    this.height = 8,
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
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, size.height), r),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_PillPainter old) =>
      old.value != value || old.color != color || old.track != track;
}
