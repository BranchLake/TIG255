import 'package:material_ui/material_ui.dart';

import '../../guide/step_list.dart';
import '../../language.dart';
import '../../storage/storage.dart';
import '../motion/animated_progress.dart';
import '../scan/scan_session_controller.dart';
import '../state/app_scope.dart';
import '../state/guide_controller.dart';
import '../widgets/empty_state.dart';
import 'guide_widgets.dart';
import 'phase_page.dart';

/// The Guide tab (Figma 2.1 "Guide – Faser"): the profile line, the
/// "Skanna skyddsrummet" card (not in Figma; the owner's choice), the notes
/// for the whole guide, then one card per phase with its progress.
///
/// Works fully offline and without AI.
class GuidePage extends StatelessWidget {
  const GuidePage({super.key});

  static String get libraryErrorTitle =>
      tr('Biblioteket kunde inte öppnas.', 'The library could not be opened.');
  static String get loadingTitle =>
      tr('Laddar guiden …', 'Loading the guide …');

  static String get resetLabel => tr('Återställ guiden', 'Reset the guide');
  static String get resetDialogTitle =>
      tr('Återställa guiden?', 'Reset the guide?');
  static String get resetDialogBody => tr(
      'Alla bockar i guiden tas bort. '
          'Skyddsrumsprofilen, foton och dokument finns kvar.',
      'All ticks in the guide are removed. '
          'The shelter profile, photos and documents are kept.');
  static String get resetCancel => tr('Avbryt', 'Cancel');
  static String get resetConfirm => tr('Återställ', 'Reset');
  static String get resetDone =>
      tr('Guiden är återställd.', 'The guide is reset.');
  static String get resetFailed => tr(
      'Guiden kunde inte återställas. Försök igen.',
      'The guide could not be reset. Try again.');

  /// "12 steg är markerade som klara." / "1 steg är markerat som klart."
  static String doneStepsLine(int done) => done == 1
      ? tr('1 steg är markerat som klart.', '1 step is marked as done.')
      : tr('$done steg är markerade som klara.',
          '$done steps are marked as done.');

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
              ScanShelterCard(onTap: () => openScanPage(context)),
              const SizedBox(height: 16),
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
      label: Text(GuidePage.resetLabel),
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
      title: Text(GuidePage.resetDialogTitle),
      content: Text(
        '${GuidePage.doneStepsLine(done)} ${GuidePage.resetDialogBody}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(minimumSize: compact),
          child: Text(GuidePage.resetCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(
            foregroundColor: error,
            minimumSize: compact,
          ),
          child: Text(GuidePage.resetConfirm),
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
                  // No space kept for a hidden badge: the title keeps its
                  // full width. The pop itself plays on 2.2.
                  if (total > 0 && done == total) ...[
                    const PhaseCompleteBadge(complete: true, size: 20),
                    const SizedBox(width: 4),
                  ],
                  AnimatedCountText(
                    GuidePage.countLabel(done, total),
                    alignment: AlignmentDirectional.centerEnd,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ExcludeSemantics(
                child: AnimatedProgressBar(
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
