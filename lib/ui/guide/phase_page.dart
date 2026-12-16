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

/// One phase, like a music app's playlist: the page is washed in the
/// phase's own light from the top, with its big number (flown in from
/// its card), its title and "X av Y klara", then the steps as one crisp
/// list. Each row has a round checkbox on the left and opens the step on
/// tap, with "Gör först", its condition and its source. A ticked step's
/// box ripples green.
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
    final tone = PhaseTone.forOrder(phase.order);
    return Scaffold(
      appBar: ShelterAppBar(
        title: 'Fas ${phase.order}',
        showSymbol: false,
        backgroundColor: tone.wash(context),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([scope.guide, scope.model]),
        builder: (context, _) {
          final guide = scope.guide;
          final steps = content.steps.stepsIn(phase.id);
          final notes = content.steps.notesFor(phase.id);
          return ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              _PhaseHeader(
                phase: phase,
                tone: tone,
                current: _isCurrent(content, guide, phase),
                done: guide.doneCount(steps),
                total: steps.length,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (scope.model.aiMode == AiMode.none) ...[
                      const InfoBanner(noAiBanner),
                      const SizedBox(height: 12),
                    ],
                    for (final note in notes) ...[
                      NoteCard(note: note, library: content.library),
                      const SizedBox(height: 8),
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
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The steps as one crisp list on a card, rows split by hairlines.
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
        borderRadius: BorderRadius.circular(Radii.card),
        boxShadow: palette.tileShadow,
        border: dark ? Border.all(color: palette.hairline) : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.card),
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

/// The phase's light falling from the top: its big number, its title,
/// "X av Y klara", a bar in its colour and a friendly line.
class _PhaseHeader extends StatelessWidget {
  const _PhaseHeader({
    required this.phase,
    required this.tone,
    required this.current,
    required this.done,
    required this.total,
  });

  final GuidePhase phase;
  final PhaseTone tone;
  final bool current;
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ShelterPalette.of(context);
    final complete = total > 0 && done == total;
    final light = tone.on(context);
    return MergeSemantics(
      child: Semantics(
        label: GuidePage.phaseSemantics(phase, done, total),
        excludeSemantics: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [tone.wash(context), theme.colorScheme.surface],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PhaseRingHero(
                  phaseId: phase.id,
                  child: Text(
                    '${phase.order}',
                    style: numeralStyle(context, size: 112, color: light),
                  ),
                ),
                const SizedBox(height: 8),
                Text(phase.title, style: theme.textTheme.headlineLarge),
                const SizedBox(height: 14),
                Row(
                  children: [
                    if (complete) ...[
                      Icon(
                        Icons.check_circle_rounded,
                        size: 22,
                        color: palette.doneText,
                      ),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: Text(
                        PhasePage.doneLabel(done, total),
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: complete ? palette.doneText : null,
                          fontFeatures: const [
                            ...legibleFeatures,
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ProgressPill(
                  value: total == 0 ? 0 : done / total,
                  color: complete ? palette.done : light,
                  track: Color.alphaBlend(
                    light.withValues(alpha: 0.18),
                    palette.track,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  PhasePage.cheer(done, total),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
