import 'package:material_ui/material_ui.dart';

import '../../guide/step_list.dart';
import '../../language.dart';
import '../../storage/storage.dart';
import '../state/app_scope.dart';
import '../state/guide_controller.dart';
import '../widgets/empty_state.dart';
import 'guide_widgets.dart';
import 'phase_page.dart';

/// The Guide tab (Figma 2.1 "Guide – Faser"): the profile line, the notes
/// for the whole guide, then one card per phase with its progress.
///
/// Works fully offline and without AI.
class GuidePage extends StatelessWidget {
  const GuidePage({super.key});

  static String get libraryErrorTitle =>
      tr('Biblioteket kunde inte öppnas.', 'The library could not be opened.');
  static String get loadingTitle =>
      tr('Laddar guiden …', 'Loading the guide …');

  /// "Källaren, Storgatan 4 · Byggår 1972", or "Byggår okänt". The name
  /// is left out when empty.
  static String profileLine(ShelterProfile profile) {
    final name = profile.name?.trim() ?? '';
    final year = profile.constructionYear;
    return [
      if (name.isNotEmpty) name,
      year == null
          ? tr('Byggår okänt', 'Build year unknown')
          : tr('Byggår $year', 'Build year $year'),
    ].join(' · ');
  }

  /// "Fas 2: Dörrar, luftsluss och reservutgång".
  static String phaseTitle(GuidePhase phase) =>
      '${tr('Fas', 'Phase')} ${phase.order}: ${phase.displayTitle}';

  /// "2 av 5".
  static String countLabel(int done, int total) =>
      tr('$done av $total', '$done of $total');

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
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              profileLine(scope.profile.value),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            if (guide.loading)
              // Static on purpose: no spinner, the load takes a moment.
              EmptyState(icon: Icons.checklist, title: loadingTitle)
            else if (content == null)
              EmptyState(
                icon: Icons.error_outline,
                title: libraryErrorTitle,
                message: tr(
                    'Guidens steg och källor kan inte visas just nu. '
                        'Starta om appen. Hjälper det inte, installera om den.',
                    'The guide\'s steps and sources cannot be shown right '
                        'now. Restart the app. If that does not help, '
                        'reinstall it.'),
              )
            else ...[
              for (final note in content.steps.notesFor(null)) ...[
                NoteCard(note: note, library: content.library),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 8),
              for (final phase in content.steps.phases) ...[
                _PhaseCard(phase: phase, content: content, guide: guide),
                const SizedBox(height: 8),
              ],
            ],
          ],
        );
      },
    );
  }
}

/// "Fasrad" in Figma: the phase title, "X av Y" and a progress bar.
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
    return Card(
      key: ValueKey('phase-${phase.id}'),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => PhasePage(phaseId: phase.id),
        )),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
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
                  const SizedBox(width: 12),
                  Text(
                    GuidePage.countLabel(done, total),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ExcludeSemantics(
                child: LinearProgressIndicator(
                  value: total == 0 ? 0 : done / total,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
