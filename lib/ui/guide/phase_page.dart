import 'package:material_ui/material_ui.dart';

import '../../guide/step_list.dart';
import '../state/app_scope.dart';
import '../state/guide_controller.dart';
import '../state/model_status.dart';
import '../design/slab.dart';
import '../design/tape.dart';
import '../theme.dart';
import '../widgets/info_banner.dart';
import '../widgets/shelter_app_bar.dart';
import 'guide_widgets.dart';
import 'step_detail_page.dart';

/// The steps of one phase, each a pressable key with a checkbox,
/// "Gör först", its condition and its source. Ticked steps turn green.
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
              for (final step in steps) ...[
                _StepCard(
                  step: step,
                  phase: phase,
                  content: content,
                  guide: guide,
                ),
                const SizedBox(height: 12),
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
    return Slab(
      key: ValueKey('step-${step.id}'),
      // A ticked step turns green, so the list reads at a glance.
      color: done ? palette.doneContainer : null,
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
      onTap: () => _openDetail(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Transform.scale(
            scale: 1.25,
            child: Checkbox(
              key: ValueKey('check-${step.id}'),
              value: done,
              semanticLabel: step.title,
              fillColor: done ? WidgetStatePropertyAll(palette.done) : null,
              checkColor: palette.onDone,
              onChanged: (v) => toggleStep(context, guide, step, v ?? false),
            ),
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
                      fontWeight: FontWeight.w600,
                      decoration: done ? TextDecoration.lineThrough : null,
                      decorationThickness: 2,
                      color: done ? palette.onDoneContainer : null,
                    ),
                  ),
                  DependsOnHint(step: step, steps: content.steps, guide: guide),
                  if (condition != null) ConditionText(condition: condition),
                  const SizedBox(height: 10),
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
            child: Icon(
              Icons.chevron_right,
              size: 28,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// The phase as a sign: its stencilled number, "X av Y klara" and tape.
class _PhaseHeader extends StatelessWidget {
  const _PhaseHeader({
    required this.order,
    required this.done,
    required this.total,
  });

  final int order;
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ShelterPalette.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Semantics(
          label: 'Fas $order',
          excludeSemantics: true,
          child: Text('Fas $order', style: theme.textTheme.headlineMedium),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                PhasePage.doneLabel(done, total),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: total > 0 && done == total ? palette.done : null,
                ),
              ),
              const SizedBox(height: 6),
              TapeGauge(value: total == 0 ? 0 : done / total, height: 12),
            ],
          ),
        ),
      ],
    );
  }
}
