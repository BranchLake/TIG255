import 'package:material_ui/material_ui.dart';

import '../../guide/step_list.dart';
import '../state/app_scope.dart';
import '../state/guide_controller.dart';
import '../state/model_status.dart';
import '../design/celebrate.dart';
import '../design/progress.dart';
import '../design/rings.dart';
import '../design/tile.dart';
import '../theme.dart';
import '../widgets/info_banner.dart';
import '../widgets/shelter_app_bar.dart';
import 'guide_page.dart';
import 'guide_widgets.dart';
import 'step_detail_page.dart';

/// One phase, like a health app's detail page: the phase's ring (flown
/// in from the summary) with "X av Y klara", then the steps as one
/// grouped list. Each row has a round checkbox on the left and opens the
/// step on tap, with "Gör först", its condition and its source. A ticked
/// step's ring ripples green.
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

  /// The heading above the steps.
  static const stepsHeading = 'Steg';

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
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              _PhaseHeader(
                phase: phase,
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
              const SectionHeader(stepsHeading),
              _StepGroup(
                children: [
                  for (final step in steps)
                    _StepRow(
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

/// The steps as one white grouped list, rows split by hairlines.
class _StepGroup extends StatelessWidget {
  const _StepGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = ShelterPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(24),
        boxShadow: palette.tileShadow,
        border: dark ? Border.all(color: palette.hairline) : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Padding(
                  padding: const EdgeInsets.only(left: _StepRow.railWidth),
                  child: Divider(height: 1, color: palette.hairline),
                ),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.step,
    required this.phase,
    required this.content,
    required this.guide,
  });

  final GuideStep step;
  final GuidePhase phase;
  final GuideContent content;
  final GuideController guide;

  static const railWidth = 54.0;

  void _openDetail(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => StepDetailPage(stepId: step.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = guide.isDone(step.id);
    final condition = step.appliesTo;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // A big round checkbox: ticking it here is the quick way; the
        // rest of the row opens the step.
        SizedBox(
          width: railWidth,
          child: Padding(
            padding: const EdgeInsets.only(top: 10, left: 3),
            child: CelebrationBurst(
              active: done,
              child: Transform.scale(
                scale: 1.35,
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
        Expanded(
          child: InkWell(
            key: ValueKey('step-${step.id}'),
            onTap: () => _openDetail(context),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 18, 8, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          step.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            decoration: done
                                ? TextDecoration.lineThrough
                                : null,
                            decorationThickness: 2,
                            color: done
                                ? theme.colorScheme.onSurfaceVariant
                                : null,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 28,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                  DependsOnHint(step: step, steps: content.steps, guide: guide),
                  if (condition != null) ConditionText(condition: condition),
                  const SizedBox(height: 10),
                  // The sources get the row's full width, under the
                  // chevron too, so a chip fits a narrow phone.
                  SourceChips(
                    library: content.library,
                    sourceIds: step.sourceIds,
                    onMore: () => _openDetail(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The phase's own ring with "X av Y klara", a bar and a friendly line.
class _PhaseHeader extends StatelessWidget {
  const _PhaseHeader({
    required this.phase,
    required this.current,
    required this.done,
    required this.total,
  });

  final GuidePhase phase;
  final bool current;
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ShelterPalette.of(context);
    final complete = total > 0 && done == total;
    final data = RingData(
      value: total == 0 ? 0 : done / total,
      state: RingData.stateOf(done: done, total: total, current: current),
    );
    final ring = PhaseRingHero(
      phaseId: phase.id,
      child: PhaseRing(
        data: data,
        size: 108,
        stroke: 12,
        child: complete
            ? Icon(Icons.check_rounded, size: 48, color: palette.doneText)
            : MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.2,
                child: Text(
                  '${phase.order}',
                  style: numeralStyle(context, size: 40),
                ),
              ),
      ),
    );
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Fas ${phase.order}',
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          PhasePage.doneLabel(done, total),
          style: theme.textTheme.headlineSmall?.copyWith(
            color: complete ? palette.doneText : null,
          ),
        ),
        const SizedBox(height: 10),
        ProgressPill(
          value: total == 0 ? 0 : done / total,
          color: current && !complete ? palette.actionDeep : null,
        ),
        const SizedBox(height: 10),
        Text(
          PhasePage.cheer(done, total),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
    return MergeSemantics(
      child: Semantics(
        label: GuidePage.phaseSemantics(phase, done, total),
        excludeSemantics: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 300) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [ring, const SizedBox(height: 14), text],
                );
              }
              return Row(
                children: [
                  ring,
                  const SizedBox(width: 18),
                  Expanded(child: text),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
