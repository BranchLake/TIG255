import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'progress.dart';

/// "Faserna som ringar", the app's signature: one ring per phase, nested
/// like a fitness app's activity rings, phase 1 outermost. A ring closes
/// as its phase's steps are ticked.
///
/// Colour follows the app's meaning: the phase you are in (the first with
/// steps left) is orange, "do this"; ticked steps in any other phase are
/// green, "done"; a phase not started is only its faint track. Nothing is
/// ever locked.

/// Where a phase stands, for its ring.
enum RingState {
  /// No step ticked, and not the phase to do next.
  open,

  /// The first phase with steps left.
  current,

  /// Some or all steps ticked, and not the current phase.
  progress,
}

/// One phase's ring: [value] is done / total.
@immutable
class RingData {
  const RingData({required this.value, required this.state});

  final double value;
  final RingState state;

  /// The ring's state from its counts.
  static RingState stateOf({
    required int done,
    required int total,
    required bool current,
  }) {
    if (current && done < total) return RingState.current;
    if (done > 0) return RingState.progress;
    return RingState.open;
  }
}

/// The colours of a ring: the arc runs from [start] to [end] over a track.
typedef _Tone = ({Color start, Color end, Color track});

_Tone _tone(ShelterPalette p, RingState state) => switch (state) {
  RingState.current => (
    start: p.actionDeep,
    end: p.action,
    track: p.action.withValues(alpha: 0.2),
  ),
  RingState.progress => (
    start: p.done,
    end: p.doneGlow,
    track: p.done.withValues(alpha: 0.18),
  ),
  RingState.open => (start: p.track, end: p.track, track: p.track),
};

/// The nested rings of every phase. Decorative for screen readers: the
/// same counts are always written out next to them.
class PhaseRings extends StatelessWidget {
  const PhaseRings({
    super.key,
    required this.rings,
    this.labels,
    this.size = 172,
    this.stroke = 12,
    this.gap = 2.5,
  });

  /// Outermost first.
  final List<RingData> rings;

  /// A short mark at the start of each ring, e.g. its phase number.
  final List<String>? labels;
  final double size;
  final double stroke;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final palette = ShelterPalette.of(context);
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    Color ink(RingState s) => switch (s) {
      RingState.current => palette.onAction,
      RingState.progress => palette.onDone,
      RingState.open => muted,
    };
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        // The rings close from empty once, when the summary first opens.
        tween: Tween(begin: 0, end: 1),
        duration: progressDuration(context) * 1.6,
        curve: Curves.easeOutCubic,
        builder: (context, t, _) => CustomPaint(
          size: Size.square(size),
          painter: _RingsPainter(
            rings: [
              for (final r in rings)
                (value: r.value * t, tone: _tone(palette, r.state)),
            ],
            labels: [
              for (var i = 0; i < rings.length; i++)
                if (labels != null && i < labels!.length)
                  (text: labels![i], color: ink(rings[i].state)),
            ],
            stroke: stroke,
            gap: gap,
          ),
        ),
      ),
    );
  }
}

/// A single phase ring with [child] in the middle, e.g. the phase number
/// or a check mark. Animates when its value changes.
class PhaseRing extends StatelessWidget {
  const PhaseRing({
    super.key,
    required this.data,
    this.size = 52,
    this.stroke = 6,
    this.child,
  });

  final RingData data;
  final double size;
  final double stroke;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final palette = ShelterPalette.of(context);
    final tone = _tone(palette, data.state);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: data.value.clamp(0, 1).toDouble()),
      duration: progressDuration(context),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => CustomPaint(
        painter: _RingsPainter(
          rings: [(value: v, tone: tone)],
          stroke: stroke,
          gap: 0,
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

class _RingsPainter extends CustomPainter {
  const _RingsPainter({
    required this.rings,
    required this.stroke,
    required this.gap,
    this.labels = const [],
  });

  final List<({double value, _Tone tone})> rings;
  final List<({String text, Color color})> labels;
  final double stroke;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    for (var i = 0; i < rings.length; i++) {
      final r = size.shortestSide / 2 - stroke / 2 - i * (stroke + gap);
      if (r <= stroke / 2) break;
      final ring = rings[i];
      final rect = Rect.fromCircle(center: c, radius: r);
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawCircle(c, r, Paint.from(p)..color = ring.tone.track);
      // The shader takes the paint's opacity, so the arc's paint is opaque.
      p.color = const Color(0xFF000000);
      final v = ring.value.clamp(0.0, 1.0);
      if (v <= 0) continue;
      final sweep = math.pi * 2 * v;
      // The gradient starts half a cap before the arc, so the round start
      // cap is drawn in the start colour too.
      final cap = (stroke / 2) / r;
      p.shader = SweepGradient(
        colors: [ring.tone.start, ring.tone.end],
        stops: const [0, 1],
        endAngle: math.min(math.pi * 2, sweep + cap),
        transform: GradientRotation(-math.pi / 2 - cap),
      ).createShader(rect);
      if (v >= 1) {
        // A closed ring: whole, its light end meeting its dark start at
        // the top, where the ring's mark sits.
        canvas.drawCircle(c, r, p);
      } else {
        canvas.drawArc(rect, -math.pi / 2, sweep, false, p);
      }
    }
    // The marks sit on each ring's start, at the top, like the glyphs
    // on a fitness app's rings.
    for (var i = 0; i < labels.length && i < rings.length; i++) {
      final r = size.shortestSide / 2 - stroke / 2 - i * (stroke + gap);
      if (r <= stroke / 2) break;
      final tp = TextPainter(
        text: TextSpan(
          text: labels[i].text,
          style: TextStyle(
            fontFamily: displayFont,
            fontSize: stroke * 0.78,
            fontWeight: FontWeight.w800,
            height: 1,
            color: labels[i].color,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, c + Offset(-tp.width / 2, -r - tp.height / 2));
      tp.dispose();
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) =>
      old.stroke != stroke ||
      old.gap != gap ||
      old.rings.length != rings.length ||
      old.labels.length != labels.length ||
      [
        for (var i = 0; i < rings.length; i++)
          rings[i].value != old.rings[i].value ||
              rings[i].tone != old.rings[i].tone,
      ].any((changed) => changed);
}

/// The shared-element flight of a phase's ring between the list and the
/// phase page. With reduced motion (system "remove animations") there is
/// no [Hero] at all, so the ring does not fly.
class PhaseRingHero extends StatelessWidget {
  const PhaseRingHero({super.key, required this.phaseId, required this.child});

  final String phaseId;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return Hero(tag: 'phase-ring-$phaseId', child: child);
  }
}
