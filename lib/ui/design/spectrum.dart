import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'progress.dart';

/// One phase's share of the guide, for [PhaseSpectrum].
typedef SpectrumPart = ({int order, int done, int total});

/// "Fasspektrumet", the Guide's signature: the whole guide as one bar cut
/// into the five phases, each as wide as its number of steps and lit in
/// its own colour as its steps are ticked. Decorative for screen readers:
/// the counts are always written out next to it.
class PhaseSpectrum extends StatelessWidget {
  const PhaseSpectrum({super.key, required this.parts, this.height = 12});

  final List<SpectrumPart> parts;
  final double height;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final palette = ShelterPalette.of(context);
    // The one entrance on the Guide: the spectrum lights up from the left
    // when the Guide first opens. Still when the system asks for reduced
    // motion.
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: progressDuration(context) * 1.6,
        curve: Curves.easeOutCubic,
        builder: (context, t, _) => Row(
          children: [
            for (var i = 0; i < parts.length; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(
                flex: parts[i].total < 1 ? 1 : parts[i].total,
                child: Builder(
                  builder: (context) {
                    final p = parts[i];
                    final tone = PhaseTone.forOrder(p.order);
                    final colour = dark ? tone.accent : tone.ink;
                    // Each part starts when the light reaches it.
                    final start = i / parts.length;
                    final local = ((t - start) * parts.length).clamp(0.0, 1.0);
                    return ProgressPill(
                      value: p.total == 0 ? 0 : local * p.done / p.total,
                      height: height,
                      color: colour,
                      track: Color.alphaBlend(
                        colour.withValues(alpha: dark ? 0.22 : 0.16),
                        palette.track,
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
