import 'package:material_ui/material_ui.dart';

import '../../guide/step_list.dart';
import '../../language.dart';
import '../motion/animated_progress.dart';
import '../motion/motion.dart';
import '../motion/pop.dart';
import '../motion/reduced_motion.dart';
import '../state/app_scope.dart';
import '../state/guide_controller.dart';
import '../state/model_status.dart';
import '../widgets/info_banner.dart';
import '../widgets/shelter_app_bar.dart';
import 'guide_widgets.dart';
import 'step_detail_page.dart';

/// Figma 2.2 "Guide – Steg (beslut)": the steps of one phase, each with a
/// checkbox, "Gör först", its condition and its source.
///
/// No AI tip rows here (Issue #8). Without AI the design shows a banner
/// "Stegen är kompletta utan AI-tips." and no placeholders per step.
class PhasePage extends StatelessWidget {
  const PhasePage({super.key, required this.phaseId});

  final String phaseId;

  static String get noAiBanner =>
      tr('Stegen är kompletta utan AI-tips.', 'The steps are complete without AI tips.');

  /// "2 av 6 klara".
  static String doneLabel(int done, int total) =>
      tr('$done av $total klara', '$done of $total done');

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
        body: Center(
            child: Text(tr('Fasen finns inte.', 'The phase does not exist.'))),
      );
    }
    final theme = Theme.of(context);
    return Scaffold(
      appBar: ShelterAppBar(title: phase.displayTitle, showSymbol: false),
      body: ListenableBuilder(
        listenable: Listenable.merge([scope.guide, scope.model]),
        builder: (context, _) {
          final guide = scope.guide;
          final steps = content.steps.stepsIn(phase.id);
          final notes = content.steps.notesFor(phase.id);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (scope.model.aiMode == AiMode.none) ...[
                InfoBanner(noAiBanner),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Expanded(
                    child: AnimatedCountText(
                      doneLabel(guide.doneCount(steps), steps.length),
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  PhaseCompleteBadge(
                    key: const ValueKey('phase-complete-badge'),
                    complete: isPhaseComplete(guide, phase.id),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ExcludeSemantics(
                child: AnimatedProgressBar(
                  value: steps.isEmpty
                      ? 0
                      : guide.doneCount(steps) / steps.length,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(height: 16),
              for (final note in notes) ...[
                NoteCard(note: note, library: content.library),
                const SizedBox(height: 8),
              ],
              for (final step in steps) ...[
                _StepCard(
                  step: step,
                  phase: phase,
                  content: content,
                  guide: guide,
                ),
                const SizedBox(height: 8),
              ],
            ],
          );
        },
      ),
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

  void _openDetail(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => StepDetailPage(stepId: step.id),
    ));
  }

  /// The title: struck through and dimmed when the step is done. Both
  /// colours are explicit so the change can animate.
  static TextStyle _titleStyle(ThemeData theme, bool done) {
    final base = theme.textTheme.bodyLarge ?? const TextStyle();
    final scheme = theme.colorScheme;
    return base.copyWith(
      color: done ? scheme.onSurfaceVariant : base.color ?? scheme.onSurface,
      decoration: done ? TextDecoration.lineThrough : TextDecoration.none,
      decorationColor: scheme.onSurfaceVariant,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = guide.isDone(step.id);
    final condition = step.appliesTo;
    return Card(
      key: ValueKey('step-${step.id}'),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetail(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PopOnActivate(
                active: done,
                child: Checkbox(
                  key: ValueKey('check-${step.id}'),
                  value: done,
                  semanticLabel: step.displayTitle,
                  onChanged: (v) =>
                      toggleStep(context, guide, step, v ?? false),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AnimatedDefaultTextStyle(
                        key: ValueKey('title-${step.id}'),
                        duration: motionDuration(context, Motion.tick),
                        curve: Motion.enter,
                        style: _titleStyle(theme, done),
                        child: Text(step.displayTitle),
                      ),
                      DependsOnHint(
                          step: step, steps: content.steps, guide: guide),
                      if (condition != null)
                        ConditionText(condition: condition),
                      const SizedBox(height: 6),
                      SourceChips(
                        library: content.library,
                        sourceIds: step.sourceIds,
                        onMore: () => _openDetail(context),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Icon(Icons.chevron_right,
                    color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
