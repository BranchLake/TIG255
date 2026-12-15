import 'package:material_ui/material_ui.dart';

import '../../guide/step_list.dart';
import '../../storage/storage.dart';
import '../state/app_scope.dart';
import '../state/guide_controller.dart';
import '../theme/shelter_theme.dart';
import '../widgets/empty_state.dart';
import '../widgets/step_meter.dart';
import 'guide_widgets.dart';
import 'phase_page.dart';

/// The Guide tab (Figma 2.1 "Guide – Faser"): the profile line, the notes
/// for the whole guide, then one card per phase with its progress.
///
/// Works fully offline and without AI.
class GuidePage extends StatelessWidget {
  const GuidePage({super.key});

  static const libraryErrorTitle = 'Biblioteket kunde inte öppnas.';
  static const loadingTitle = 'Laddar guiden …';

  /// "Källaren, Storgatan 4 · Byggår 1972", or "Byggår okänt". The name
  /// is left out when empty.
  static String profileLine(ShelterProfile profile) {
    final name = profile.name?.trim() ?? '';
    final year = profile.constructionYear;
    return [
      if (name.isNotEmpty) name,
      year == null ? 'Byggår okänt' : 'Byggår $year',
    ].join(' · ');
  }

  /// "Fas 2: Dörrar, luftsluss och reservutgång".
  static String phaseTitle(GuidePhase phase) =>
      'Fas ${phase.order}: ${phase.title}';

  /// "2 av 5".
  static String countLabel(int done, int total) => '$done av $total';

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([scope.profile, scope.guide]),
      builder: (context, _) {
        final guide = scope.guide;
        final content = guide.content;
        return ListView(
          padding: const EdgeInsets.fromLTRB(
              Space.l, Space.l, Space.l, Space.xl),
          children: [
            Text(
              profileLine(scope.profile.value),
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: Space.l),
            if (guide.loading)
              // Static on purpose: no spinner, the load takes a moment.
              const EmptyState(icon: Icons.checklist, title: loadingTitle)
            else if (content == null)
              const EmptyState(
                icon: Icons.error_outline,
                title: libraryErrorTitle,
                message: 'Guidens steg och källor kan inte visas just nu. '
                    'Starta om appen. Hjälper det inte, installera om den.',
              )
            else ...[
              for (final note in content.steps.notesFor(null)) ...[
                NoteCard(note: note, library: content.library),
                const SizedBox(height: Space.s),
              ],
              const SizedBox(height: Space.m),
              for (final phase in content.steps.phases) ...[
                _PhaseCard(phase: phase, content: content, guide: guide),
                const SizedBox(height: Space.m),
              ],
            ],
          ],
        );
      },
    );
  }
}

/// "Fasrad" in Figma: the phase title, "X av Y" and the step meter.
class _PhaseCard extends StatelessWidget {
  const _PhaseCard({
    required this.phase,
    required this.content,
    required this.guide,
  });

  final GuidePhase phase;
  final GuideContent content;
  final GuideController guide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final steps = content.steps.stepsIn(phase.id);
    final done = guide.doneCount(steps);
    final total = steps.length;
    final complete = total > 0 && done == total;
    return Card(
      key: ValueKey('phase-${phase.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => PhasePage(phaseId: phase.id),
        )),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              Space.l, Space.l, Space.m, Space.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      GuidePage.phaseTitle(phase),
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(width: Space.m),
                  if (complete)
                    Padding(
                      padding: const EdgeInsets.only(right: Space.xs),
                      child: Icon(Icons.check_circle,
                          size: 20, color: ShelterColors.of(context).success),
                    ),
                  Text(
                    GuidePage.countLabel(done, total),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Icon(Icons.chevron_right,
                      color: theme.colorScheme.onSurfaceVariant),
                ],
              ),
              const SizedBox(height: Space.m),
              Padding(
                padding: const EdgeInsets.only(right: Space.xs),
                child: StepMeter(done: done, total: total),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
