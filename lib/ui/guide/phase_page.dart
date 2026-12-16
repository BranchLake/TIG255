import 'package:material_ui/material_ui.dart';

import '../../guide/step_list.dart';
import '../state/app_scope.dart';
import '../state/guide_controller.dart';
import '../state/model_status.dart';
import '../design/celebrate.dart';
import '../design/path.dart';
import '../design/progress.dart';
import '../design/slab.dart';
import '../theme.dart';
import '../widgets/info_banner.dart';
import '../widgets/shelter_app_bar.dart';
import 'guide_widgets.dart';
import 'step_detail_page.dart';

/// The steps of one phase as a short trail: a round checkbox per step on
/// the left, and the step as a pressable card with "Gör först", its
/// condition and its source. Ticked steps turn green, with a small burst.
///
/// No AI tip rows here (Issue #8). Without AI the design shows a banner
/// "Stegen är kompletta utan AI-tips." and no placeholders per step.
class PhasePage extends StatelessWidget {
  const PhasePage({super.key, required this.phaseId});

  final String phaseId;

  /// True when [phase] is the first phase with steps left.
  static bool _isCurrent(
    GuideContent content,
    GuideController guide,
    GuidePhase phase,
  ) {
    for (final p in content.steps.phases) {
      final s = content.steps.stepsIn(p.id);
      if (guide.doneCount(s) < s.length) return p.id == phase.id;
    }
    return false;
  }

  static const noAiBanner = 'Stegen är kompletta utan AI-tips.';

  /// "2 av 6 klara".
  static String doneLabel(int done, int total) => '$done av $total klara';

  /// A friendly line under the count. Real progress only.
  static String cheer(int done, int total) {
    if (total > 0 && done >= total) return 'Fasen är klar. Snyggt jobbat!';
    if (done == 0) return 'Bocka av varje steg när det är gjort.';
    return 'Bra! ${total - done} kvar i den här fasen.';
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final content = scope.guide.content;
    final phase = content?.steps.phases
        .where((p) => p.id == phaseId)
        .firstOrNull;
    if (content == null || phase == null) {
      return Scaffold(
        appBar: const ShelterAppBar(title: 'Guide', showSymbol: false),
        body: const Center(child: Text('Fasen finns inte.')),
      );
    }
    return Scaffold(
      appBar: ShelterAppBar(title: phase.title, showSymbol: false),
      body: ListenableBuilder(
        listenable: Listenable.merge([scope.guide, scope.model]),
        builder: (context, _) {
          final guide = scope.guide;
          final steps = content.steps.stepsIn(phase.id);
          final notes = content.steps.notesFor(phase.id);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _PhaseHeader(
                order: phase.order,
                current: _isCurrent(content, guide, phase),
                done: guide.doneCount(steps),
                total: steps.length,
              ),
              const SizedBox(height: 16),
              if (scope.model.aiMode == AiMode.none) ...[
                const InfoBanner(noAiBanner),
                const SizedBox(height: 12),
              ],
              for (final note in notes) ...[
                NoteCard(note: note, library: content.library),
                const SizedBox(height: 10),
              ],
              _StepTrail(
                children: [
                  for (final step in steps)
                    _StepCard(
                      step: step,
                      phase: phase,
                      content: content,
                      guide: guide,
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The steps with a line behind their checkboxes, like stops on a trail.
class _StepTrail extends StatelessWidget {
  const _StepTrail({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = ShelterPalette.of(context);
    return Stack(
      children: [
        Positioned(
          left: _StepCard.railWidth / 2 - 3,
          top: 30,
          bottom: 40,
          child: ExcludeSemantics(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: palette.track,
                borderRadius: BorderRadius.circular(3),
              ),
              child: const SizedBox(width: 6),
            ),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final c in children) ...[c, const SizedBox(height: 14)],
          ],
        ),
      ],
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.step,
    required this.phase,
    required this.content,
    required this.guide,
  });

  final GuideStep step;
  final GuidePhase phase;
  final GuideContent content;
  final GuideController guide;

  static const railWidth = 56.0;

  void _openDetail(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => StepDetailPage(stepId: step.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ShelterPalette.of(context);
    final done = guide.isDone(step.id);
    final condition = step.appliesTo;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The trail stop: a big round checkbox on the line. Ticking it
        // here is the quick way; the card opens the step.
        SizedBox(
          width: railWidth,
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: 1,
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: CelebrationBurst(
                active: done,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    shape: BoxShape.circle,
                  ),
                  child: Transform.scale(
                    scale: 1.45,
                    child: Checkbox(
                      key: ValueKey('check-${step.id}'),
                      value: done,
                      semanticLabel: step.title,
                      onChanged: (v) =>
                          toggleStep(context, guide, step, v ?? false),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Slab(
            key: ValueKey('step-${step.id}'),
            // A ticked step turns green, so the list reads at a glance.
            color: done ? palette.doneContainer : null,
            lipColor: done ? palette.done : null,
            radius: 20,
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
            onTap: () => _openDetail(context),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        step.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          decoration: done ? TextDecoration.lineThrough : null,
                          decorationThickness: 2,
                          color: done ? palette.onDoneContainer : null,
                        ),
                      ),
                      DependsOnHint(
                        step: step,
                        steps: content.steps,
                        guide: guide,
                      ),
                      if (condition != null)
                        ConditionText(condition: condition),
                      const SizedBox(height: 10),
                      SourceChips(
                        library: content.library,
                        sourceIds: step.sourceIds,
                        onMore: () => _openDetail(context),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 30,
                  color: done
                      ? palette.onDoneContainer
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The phase's own medallion with "X av Y klara", a progress bar and a
/// friendly line.
class _PhaseHeader extends StatelessWidget {
  const _PhaseHeader({
    required this.order,
    required this.current,
    required this.done,
    required this.total,
  });

  final int order;
  final bool current;
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ShelterPalette.of(context);
    final complete = total > 0 && done == total;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Semantics(
          label: 'Fas $order',
          excludeSemantics: true,
          child: PhaseMedallion(
            number: order,
            state: complete
                ? MedallionState.done
                : (current ? MedallionState.current : MedallionState.open),
            value: total == 0 ? 0 : done / total,
            size: 92,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                PhasePage.doneLabel(done, total),
                style: theme.textTheme.titleLarge?.copyWith(
                  color: complete ? palette.doneText : null,
                ),
              ),
              const SizedBox(height: 8),
              ProgressPill(value: total == 0 ? 0 : done / total),
              const SizedBox(height: 8),
              Text(
                PhasePage.cheer(done, total),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
