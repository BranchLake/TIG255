import 'package:material_ui/material_ui.dart';

import '../design/progress.dart';
import '../state/app_scope.dart';
import '../theme.dart';
import 'guide_page.dart';
import 'step_detail_page.dart';

/// "Pågående steg": the step to do next, in a bar that stays above the
/// tabs like a music app's player. It glows in its phase's colour, shows
/// the phase's progress as a thin line along its foot, and opens the step
/// on tap. Hidden while the guide loads and once every step is ticked.
class NowPlayingBar extends StatelessWidget {
  const NowPlayingBar({super.key});

  static const label = 'Pågående steg';
  static const openLabel = 'Öppna steget';

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return ListenableBuilder(
      listenable: scope.guide,
      builder: (context, _) {
        final guide = scope.guide;
        final content = guide.content;
        final next = content == null
            ? null
            : GuidePage.nextStep(content, guide);
        final phase = next == null
            ? null
            : content!.steps.phases
                  .where((p) => p.id == next.phaseId)
                  .firstOrNull;
        if (content == null || next == null || phase == null) {
          return const SizedBox.shrink();
        }
        final theme = Theme.of(context);
        final tone = PhaseTone.forOrder(phase.order);
        final inPhase = content.steps.stepsIn(phase.id);
        final done = guide.doneCount(inPhase);
        const onBar = Colors.white;
        final radius = BorderRadius.circular(Radii.card);
        return Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
          child: Semantics(
            button: true,
            label:
                '$label: ${next.title}. '
                '${GuidePage.phaseSemantics(phase, done, inPhase.length)}. '
                '$openLabel',
            excludeSemantics: true,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                gradient: LinearGradient(
                  colors: [tone.deep, Color.lerp(tone.deep, tone.deeper, 0.7)!],
                ),
                boxShadow: tone.glow(context, strength: 0.8),
              ),
              child: Material(
                type: MaterialType.transparency,
                borderRadius: radius,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: const ValueKey('now-playing'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => StepDetailPage(stepId: next.id),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                        child: Row(
                          children: [
                            // The phase number as the "cover".
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.28),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: SizedBox.square(
                                dimension: 44,
                                child: Center(
                                  child: Text(
                                    '${phase.order}',
                                    style: numeralStyle(
                                      context,
                                      size: 26,
                                      color: tone.accent,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    label,
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(color: onBar),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    next.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(color: onBar),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            // The bright "play" key.
                            DecoratedBox(
                              decoration: const BoxDecoration(
                                color: onBar,
                                shape: BoxShape.circle,
                              ),
                              child: SizedBox.square(
                                dimension: 48,
                                child: Icon(
                                  Icons.arrow_forward_rounded,
                                  color: tone.deeper,
                                  size: 26,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      ProgressPill(
                        value: inPhase.isEmpty ? 0 : done / inPhase.length,
                        height: 3,
                        color: onBar,
                        track: onBar.withValues(alpha: 0.2),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
