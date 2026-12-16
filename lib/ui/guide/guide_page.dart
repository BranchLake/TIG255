import 'package:material_ui/material_ui.dart';

import '../../guide/step_list.dart';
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

  static const libraryErrorTitle = 'Biblioteket kunde inte öppnas.';
  static const loadingTitle = 'Laddar guiden …';

  static const resetLabel = 'Återställ guiden';
  static const resetDialogTitle = 'Återställa guiden?';
  static const resetDialogBody = 'Alla bockar i guiden tas bort. '
      'Skyddsrumsprofilen, foton och dokument finns kvar.';
  static const resetCancel = 'Avbryt';
  static const resetConfirm = 'Återställ';
  static const resetDone = 'Guiden är återställd.';
  static const resetFailed =
      'Guiden kunde inte återställas. Försök igen.';

  /// "12 steg är markerade som klara." / "1 steg är markerat som klart."
  static String doneStepsLine(int done) => done == 1
      ? '1 steg är markerat som klart.'
      : '$done steg är markerade som klara.';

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
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 8),
              for (final phase in content.steps.phases) ...[
                _PhaseCard(phase: phase, content: content, guide: guide),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 8),
              Center(
                child: _ResetButton(
                  guide: guide,
                  done: guide.doneCount(content.steps.steps),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// "Återställ guiden" under the last phase: asks first, then unticks
/// every step. Disabled when no step is done.
class _ResetButton extends StatelessWidget {
  const _ResetButton({required this.guide, required this.done});

  final GuideController guide;
  final int done;

  Future<void> _reset(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => _ResetDialog(done: done),
    );
    if (confirmed != true || !context.mounted) return;
    final ok = guide.resetAll();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(ok ? GuidePage.resetDone : GuidePage.resetFailed),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    return TextButton.icon(
      key: const ValueKey('guide-reset'),
      onPressed: done == 0 ? null : () => _reset(context),
      style: TextButton.styleFrom(
        foregroundColor: error,
        minimumSize: const Size(48, 48),
      ),
      icon: const Icon(Icons.restart_alt),
      label: const Text(GuidePage.resetLabel),
    );
  }
}

/// Confirms the reset. Pops true on "Återställ"; anything else is a no.
class _ResetDialog extends StatelessWidget {
  const _ResetDialog({required this.done});

  final int done;

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    // The theme makes text buttons full width; in a dialog they sit side
    // by side, still with a 48 dp tap target.
    const compact = Size(64, 48);
    return AlertDialog(
      icon: const Icon(Icons.restart_alt),
      title: const Text(GuidePage.resetDialogTitle),
      content: Text(
        '${GuidePage.doneStepsLine(done)} ${GuidePage.resetDialogBody}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(minimumSize: compact),
          child: const Text(GuidePage.resetCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(
            foregroundColor: error,
            minimumSize: compact,
          ),
          child: const Text(GuidePage.resetConfirm),
        ),
      ],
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
