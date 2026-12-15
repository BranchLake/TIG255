import 'package:material_ui/material_ui.dart';

import '../../guide/step_list.dart';
import '../state/app_scope.dart';
import '../state/guide_controller.dart';
import '../state/model_status.dart';
import '../theme/shelter_theme.dart';
import '../widgets/info_banner.dart';
import '../widgets/shelter_app_bar.dart';
import '../widgets/step_meter.dart';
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

  static const noAiBanner = 'Stegen är kompletta utan AI-tips.';

  /// "2 av 6 klara".
  static String doneLabel(int done, int total) => '$done av $total klara';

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
    final theme = Theme.of(context);
    return Scaffold(
      appBar: ShelterAppBar(title: phase.title, showSymbol: false),
      body: ListenableBuilder(
        listenable: Listenable.merge([scope.guide, scope.model]),
        builder: (context, _) {
          final guide = scope.guide;
          final steps = content.steps.stepsIn(phase.id);
          final notes = content.steps.notesFor(phase.id);
          final done = guide.doneCount(steps);
          return ListView(
            padding: const EdgeInsets.fromLTRB(
                Space.l, Space.l, Space.l, Space.xl),
            children: [
              if (scope.model.aiMode == AiMode.none) ...[
                const InfoBanner(noAiBanner),
                const SizedBox(height: Space.l),
              ],
              Text(
                doneLabel(done, steps.length),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: Space.s),
              StepMeter(done: done, total: steps.length, height: 12),
              const SizedBox(height: Space.l),
              for (final note in notes) ...[
                NoteCard(note: note, library: content.library),
                const SizedBox(height: Space.s),
              ],
              for (final step in steps) ...[
                _StepCard(
                  step: step,
                  phase: phase,
                  content: content,
                  guide: guide,
                ),
                const SizedBox(height: Space.s),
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = guide.isDone(step.id);
    final condition = step.appliesTo;
    final scheme = theme.colorScheme;
    return Card(
      key: ValueKey('step-${step.id}'),
      // A ticked step steps back: no fill, so open steps stand out.
      color: done ? scheme.surface : null,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetail(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.xs, Space.xs, Space.xs, Space.s),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                key: ValueKey('check-${step.id}'),
                value: done,
                semanticLabel: step.title,
                onChanged: (v) => toggleStep(context, guide, step, v ?? false),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        step.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          decoration:
                              done ? TextDecoration.lineThrough : null,
                          color: done ? scheme.onSurfaceVariant : null,
                          fontWeight: done ? FontWeight.w500 : null,
                        ),
                      ),
                      DependsOnHint(
                          step: step, steps: content.steps, guide: guide),
                      if (condition != null)
                        ConditionText(condition: condition),
                      const SizedBox(height: Space.xs),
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
                    color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
