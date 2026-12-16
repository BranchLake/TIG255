import 'package:material_ui/material_ui.dart';

import '../../guide/step_list.dart';
import '../../storage/storage.dart';
import '../state/app_scope.dart';
import '../state/guide_controller.dart';
import '../design/slab.dart';
import '../design/tape.dart';
import '../theme.dart';
import '../widgets/empty_state.dart';
import '../widgets/shelter_app_bar.dart' show ShelterSymbol;
import 'guide_widgets.dart';
import 'phase_page.dart';

/// The Guide tab: the shelter as a sign with the whole guide's progress,
/// the notes for the whole guide, then one key per phase.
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

  /// "7 av 18 steg klara", for screen readers.
  static String totalLabel(int done, int total) => '$done av $total steg klara';

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([scope.profile, scope.guide]),
      builder: (context, _) {
        final guide = scope.guide;
        final content = guide.content;
        final steps = content?.steps.steps ?? const <GuideStep>[];
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            _ShelterSign(
              profile: scope.profile.value,
              done: content == null ? null : guide.doneCount(steps),
              total: steps.length,
            ),
            const SizedBox(height: 20),
            if (guide.loading)
              // Static on purpose: no spinner, the load takes a moment.
              const EmptyState(icon: Icons.checklist, title: loadingTitle)
            else if (content == null)
              const EmptyState(
                icon: Icons.error_outline,
                title: libraryErrorTitle,
                message:
                    'Guidens steg och källor kan inte visas just nu. '
                    'Starta om appen. Hjälper det inte, installera om den.',
              )
            else ...[
              for (final note in content.steps.notesFor(null)) ...[
                NoteCard(note: note, library: content.library),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 10),
              for (final phase in content.steps.phases) ...[
                _PhaseCard(phase: phase, content: content, guide: guide),
                const SizedBox(height: 14),
              ],
            ],
          ],
        );
      },
    );
  }
}

/// The hero: the shelter as a sign, like the one on its door, with the
/// whole guide's progress as hazard tape.
class _ShelterSign extends StatelessWidget {
  const _ShelterSign({
    required this.profile,
    required this.done,
    required this.total,
  });

  final ShelterProfile profile;

  /// Null when the guide isn't loaded.
  final int? done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ShelterPalette.of(context);
    const paper = Color(0xFFF1F2EE);
    final places = profile.places;
    final done = this.done;
    return Container(
      decoration: BoxDecoration(
        color: palette.dock,
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  GuidePage.profileLine(profile),
                  style: theme.textTheme.titleMedium?.copyWith(color: paper),
                ),
              ),
              const SizedBox(width: 12),
              const ShelterSymbol(size: 32),
            ],
          ),
          if (places != null) ...[
            const SizedBox(height: 2),
            Text(
              '$places platser',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: palette.onDock,
              ),
            ),
          ],
          if (done != null && total > 0) ...[
            const SizedBox(height: 14),
            MergeSemantics(
              child: Semantics(
                label: GuidePage.totalLabel(done, total),
                excludeSemantics: true,
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: 10,
                  children: [
                    Text(
                      '$done',
                      style: theme.textTheme.displayMedium?.copyWith(
                        color: signalYellow,
                        height: 0.9,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        'av $total steg klara',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: paper,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            TapeGauge(
              value: done / total,
              height: 16,
              fill: signalYellow,
              track: const Color(0xFF34373E),
              stripe: const Color(0x55FFD60A),
              edge: const Color(0xFF4A4E57),
            ),
          ],
        ],
      ),
    );
  }
}

/// A phase as a key: its stencilled number, title, tape and "X av Y".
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
    final palette = ShelterPalette.of(context);
    final steps = content.steps.stepsIn(phase.id);
    final done = guide.doneCount(steps);
    final total = steps.length;
    final complete = total > 0 && done == total;
    return Slab(
      key: ValueKey('phase-${phase.id}'),
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 14),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => PhasePage(phaseId: phase.id)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The phase number, stencilled like a door number. Green when
          // every step in the phase is ticked.
          Semantics(
            label: complete ? 'Fas ${phase.order}, klar' : 'Fas ${phase.order}',
            excludeSemantics: true,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: complete ? palette.done : palette.signal,
                borderRadius: BorderRadius.circular(12),
              ),
              child: SizedBox(
                width: 56,
                height: 64,
                child: Center(
                  child: MediaQuery.withNoTextScaling(
                    child: Text(
                      '${phase.order}',
                      style: theme.textTheme.displaySmall?.copyWith(
                        color: complete ? palette.onDone : palette.onSignal,
                        fontSize: 46,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(phase.title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 10),
                TapeGauge(value: total == 0 ? 0 : done / total, height: 10),
                const SizedBox(height: 6),
                Text(
                  GuidePage.countLabel(done, total),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: complete
                        ? palette.done
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2),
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
