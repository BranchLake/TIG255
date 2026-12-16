import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// "Tejpen", the app's signature: a progress gauge drawn like the hazard
/// tape on a shelter's thresholds. The part still to do is striped; the
/// part that is done is solid. When a step is ticked, the solid part
/// grows (instantly when the system asks for reduced motion).
class TapeGauge extends StatelessWidget {
  const TapeGauge({
    super.key,
    required this.value,
    this.height = 14,
    this.fill,
    this.track,
    this.stripe,
    this.edge,
    this.onSignal = false,
  });

  /// 0–1.
  final double value;
  final double height;

  /// The solid colour. Defaults to ink in light mode, yellow in dark.
  final Color? fill;

  /// Overrides for a gauge on a dark slab.
  final Color? track;
  final Color? stripe;
  final Color? edge;

  /// True when drawn on a signal-yellow surface.
  final bool onSignal;

  @override
  Widget build(BuildContext context) {
    final palette = ShelterPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final solid = fill ?? (onSignal || !dark ? ink : signalYellow);
    final track = this.track ??
        (onSignal ? const Color(0xFFFFE877) : palette.tapeTrack);
    final stripe = this.stripe ??
        (onSignal ? const Color(0x401C1E23) : palette.tapeStripe);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: value.clamp(0, 1).toDouble()),
        duration: reduce ? Duration.zero : const Duration(milliseconds: 520),
        curve: Curves.easeOutBack,
        builder: (context, v, _) => CustomPaint(
          size: Size(double.infinity, height),
          painter: _TapePainter(
            value: v,
            solid: solid,
            track: track,
            stripe: stripe,
            edge: edge ?? (onSignal || !dark ? ink : palette.edge),
          ),
        ),
      ),
    );
  }
}

class _TapePainter extends CustomPainter {
  const _TapePainter({
    required this.value,
    required this.solid,
    required this.track,
    required this.stripe,
    required this.edge,
  });

  final double value;
  final Color solid;
  final Color track;
  final Color stripe;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    final outer = RRect.fromRectAndRadius(Offset.zero & size, r);
    canvas.save();
    canvas.clipRRect(outer);
    canvas.drawRect(Offset.zero & size, Paint()..color = track);
    // Diagonal stripes, 45°, across the whole track.
    final p = Paint()
      ..color = stripe
      ..strokeWidth = size.height * 0.45;
    final step = size.height * 1.1;
    for (var x = -size.height; x < size.width + size.height; x += step) {
      canvas.drawLine(Offset(x, size.height + 2), Offset(x + size.height + 4, -2), p);
    }
    final w = size.width * math.max(0, value);
    if (w > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(0, 0, math.max(w, size.height), size.height), r),
        Paint()..color = solid,
      );
    }
    canvas.restore();
    canvas.drawRRect(
      outer.deflate(0.75),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = edge,
    );
  }

  @override
  bool shouldRepaint(_TapePainter old) =>
      old.value != value ||
      old.solid != solid ||
      old.track != track ||
      old.stripe != stripe ||
      old.edge != edge;
}

/// A strip of hazard tape: yellow and ink at 45°. The edge under the top
/// bar.
class HazardStrip extends StatelessWidget {
  const HazardStrip({super.key, this.height = 6});

  final double height;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(
          size: Size(double.infinity, height),
          painter: const _HazardPainter(),
        ),
      );
}

class _HazardPainter extends CustomPainter {
  const _HazardPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = signalYellow);
    final band = 10.0;
    final p = Paint()..color = ink;
    for (var x = -size.height; x < size.width + size.height; x += band * 2) {
      final path = Path()
        ..moveTo(x, size.height)
        ..lineTo(x + band, size.height)
        ..lineTo(x + band + size.height, 0)
        ..lineTo(x + size.height, 0)
        ..close();
      canvas.drawPath(path, p);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HazardPainter oldDelegate) => false;
}

/// The hazard strip as an [AppBar.bottom], for top bars that aren't a
/// ShelterAppBar.
const hazardBottom = PreferredSize(
  preferredSize: Size.fromHeight(6),
  child: HazardStrip(),
);
