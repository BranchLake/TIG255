import 'package:material_ui/material_ui.dart';

import '../../guide/step_list.dart';
import '../../storage/storage.dart';
import '../state/app_scope.dart';
import '../state/guide_controller.dart';
import '../design/progress.dart';
import '../design/rings.dart';
import '../design/spectrum.dart';
import '../design/tile.dart';
import '../theme.dart';
import '../widgets/empty_state.dart';
import 'guide_search_page.dart';
import 'guide_widgets.dart';
import 'phase_page.dart';

/// The Guide tab: the shelter, the count of ticked steps as a big
/// number, the phase spectrum, the search entry, the notes for the whole
/// guide, then one card per phase in its own colour. The step to do
/// next lives in the shell's "Pågående steg" bar.
///
/// Works fully offline and without AI. Real progress only: no clock, no
/// points, nothing locked.
class GuidePage extends StatelessWidget {
  const GuidePage({super.key});

  static const libraryErrorTitle = 'Biblioteket kunde inte öppnas.';
  static const libraryErrorMessage =
      'Guidens steg och källor kan inte visas just nu. '
      'Starta om appen. Hjälper det inte, installera om den.';
  static const loadingTitle = 'Laddar guiden …';

  /// The tag on the first phase with steps left.
  static const hereLabel = 'Fortsätt här';

  /// The section headings.
  static const notesHeading = 'Gäller hela guiden';
  static const phasesHeading = 'Faser';

  /// The card that replaces the next step once every step is ticked.
  static const allDoneTitle = 'Alla steg är bockade';
  static const allDoneNote =
      'Appen kan inte godkänna skyddsrummet. Har du frågor, kontakta en '
      'skyddsrumssakkunnig.';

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

  /// "7 av 18 steg klara".
  static String totalLabel(int done, int total) => '$done av $total steg klara';

  /// "Fas 1, Rensa och tillträde, 1 av 5 klara", for screen readers.
  static String phaseSemantics(GuidePhase phase, int done, int total) =>
      'Fas ${phase.order}, ${phase.title}, $done av $total klara';

  /// A friendly line about real progress. Never says the shelter is ready,
  /// approved or safe: only how many steps are ticked.
  static String cheer(int done, int total) {
    if (done == 0) return 'Ett steg i taget. Börja var du vill.';
    if (done >= total) return 'Alla steg är bockade.';
    final left = total - done;
    if (done * 2 >= total) return 'Mer än halvvägs! $left steg kvar.';
    return 'Bra start! $left steg kvar.';
  }

  /// The first phase with steps left, or null when all are done.
  static String? currentPhaseId(GuideContent content, GuideController guide) =>
      content.steps.phases
          .where((p) {
            final s = content.steps.stepsIn(p.id);
            return guide.doneCount(s) < s.length;
          })
          .firstOrNull
          ?.id;

  /// The first unticked step in guide order, or null when all are done.
  static GuideStep? nextStep(GuideContent content, GuideController guide) =>
      content.steps.steps.where((s) => !guide.isDone(s.id)).firstOrNull;

  /// The search entry under the count.
  static const searchLabel = 'Sök i guiden och källorna';

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([scope.profile, scope.guide]),
      builder: (context, _) {
        final guide = scope.guide;
        final content = guide.content;
        final steps = content?.steps.steps ?? const <GuideStep>[];
        final profile = scope.profile.value;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            _ShelterLine(profile: profile),
            const SizedBox(height: 20),
            if (guide.loading)
              // Static on purpose: no spinner, the load takes a moment.
              const EmptyState(icon: Icons.checklist, title: loadingTitle)
            else if (content == null)
              const EmptyState(
                icon: Icons.error_outline,
                title: libraryErrorTitle,
                message: libraryErrorMessage,
              )
            else ...[
              _Summary(
                content: content,
                guide: guide,
                done: guide.doneCount(steps),
                total: steps.length,
              ),
              const SizedBox(height: 20),
              _SearchEntry(content: content),
              if (nextStep(content, guide) == null) ...[
                const SizedBox(height: 12),
                const AllDoneCard(),
              ],
              if (content.steps.notesFor(null).isNotEmpty) ...[
                const SectionHeader(notesHeading),
                for (final note in content.steps.notesFor(null)) ...[
                  NoteCard(note: note, library: content.library),
                  const SizedBox(height: 8),
                ],
              ],
              const SectionHeader(phasesHeading),
              for (final phase in content.steps.phases) ...[
                _PhaseCard(content: content, guide: guide, phase: phase),
                const SizedBox(height: 10),
              ],
            ],
          ],
        );
      },
    );
  }
}

/// The shelter's name, year and places, quietly under the title.
class _ShelterLine extends StatelessWidget {
  const _ShelterLine({required this.profile});

  final ShelterProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final places = profile.places;
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Wrap(
        spacing: 12,
        children: [
          Text(GuidePage.profileLine(profile), style: muted),
          if (places != null) Text('$places platser', style: muted),
        ],
      ),
    );
  }
}

/// The count, big like a balance: "4 av 18", "steg klara", a friendly
/// line, then the phase spectrum.
class _Summary extends StatelessWidget {
  const _Summary({
    required this.content,
    required this.guide,
    required this.done,
    required this.total,
  });

  final GuideContent content;
  final GuideController guide;
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final count = MergeSemantics(
      child: Semantics(
        label: GuidePage.totalLabel(done, total),
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Follows the system text size; only if the number no longer
            // fits the width does it shrink to fit.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text('$done', style: numeralStyle(context, size: 96)),
                  const SizedBox(width: 10),
                  Text(
                    'av $total',
                    style: numeralStyle(
                      context,
                      size: 34,
                      color: muted,
                      weight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'steg klara',
              style: theme.textTheme.titleLarge?.copyWith(color: muted),
            ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        count,
        const SizedBox(height: 18),
        PhaseSpectrum(
          parts: [
            for (final p in content.steps.phases)
              (
                order: p.order,
                done: guide.doneCount(content.steps.stepsIn(p.id)),
                total: content.steps.stepsIn(p.id).length,
              ),
          ],
        ),
        const SizedBox(height: 14),
        Text(GuidePage.cheer(done, total), style: theme.textTheme.titleMedium),
      ],
    );
  }
}

/// "Sök i guiden och källorna": looks like a search field, opens the
/// search page.
class _SearchEntry extends StatelessWidget {
  const _SearchEntry({required this.content});

  final GuideContent content;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Semantics(
      button: true,
      label: GuidePage.searchLabel,
      excludeSemantics: true,
      child: Tile(
        key: const ValueKey('guide-search'),
        radius: 14,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => GuideSearchPage(content: content),
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.search_rounded,
              size: 24,
              color: theme.colorScheme.onSurface,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                GuidePage.searchLabel,
                style: theme.textTheme.bodyLarge?.copyWith(color: muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Takes the ongoing step's place once every step is ticked.
class AllDoneCard extends StatelessWidget {
  const AllDoneCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ShelterPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.doneContainer,
        borderRadius: BorderRadius.circular(Radii.card),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.done,
                  shape: BoxShape.circle,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Icon(Icons.check_rounded, color: palette.onDone),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    GuidePage.allDoneTitle,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: palette.onDoneContainer,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    GuidePage.allDoneNote,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: palette.onDoneContainer,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One phase as a card in its own colour, like a bank card: the big
/// phase number, the title, "X av Y" and a bar. The number flies to the
/// phase page when opened.
class _PhaseCard extends StatelessWidget {
  const _PhaseCard({
    required this.content,
    required this.guide,
    required this.phase,
  });

  final GuideContent content;
  final GuideController guide;
  final GuidePhase phase;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ShelterPalette.of(context);
    final tone = PhaseTone.forOrder(phase.order);
    final steps = content.steps.stepsIn(phase.id);
    final done = guide.doneCount(steps);
    final total = steps.length;
    final complete = total > 0 && done == total;
    final current = phase.id == GuidePage.currentPhaseId(content, guide);
    const onCard = Colors.white;
    return MergeSemantics(
      child: Semantics(
        button: true,
        label: GuidePage.phaseSemantics(phase, done, total),
        child: Tile(
          key: ValueKey('phase-${phase.id}'),
          radius: 20,
          gradient: tone.cardGradient,
          shadows: current ? tone.glow(context) : null,
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 16),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PhasePage(phaseId: phase.id),
            ),
          ),
          child: ExcludeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 48,
                  child: PhaseRingHero(
                    phaseId: phase.id,
                    child: Text(
                      '${phase.order}',
                      style: numeralStyle(context, size: 52, color: onCard),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (current) ...[
                        _HerePill(color: tone.deeper),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        phase.title,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: onCard,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          if (complete) ...[
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: palette.done,
                                shape: BoxShape.circle,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(2),
                                child: Icon(
                                  Icons.check_rounded,
                                  size: 16,
                                  color: palette.onDone,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Flexible(
                            child: Text(
                              GuidePage.countLabel(done, total),
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: onCard,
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
                        height: 5,
                        color: onCard,
                        track: onCard.withValues(alpha: 0.24),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 28,
                  color: onCard,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Fortsätt här": a white tag on the phase to do next.
class _HerePill extends StatelessWidget {
  const _HerePill({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(Radii.tag),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(
          GuidePage.hereLabel,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: color, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
