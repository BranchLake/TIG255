import 'package:material_ui/material_ui.dart';

import '../../guide/step_list.dart';
import '../../storage/storage.dart';
import '../state/app_scope.dart';
import '../state/guide_controller.dart';
import '../design/rings.dart';
import '../design/tile.dart';
import '../theme.dart';
import '../widgets/empty_state.dart';
import 'guide_widgets.dart';
import 'phase_page.dart';
import 'step_detail_page.dart';

/// The Guide tab as a summary ("Översikt"): the shelter, the phases as
/// nested rings with the count of ticked steps, a large card with the
/// next step, the notes for the whole guide, then one tile per phase.
///
/// Works fully offline and without AI. Real progress only: no clock, no
/// points, nothing locked.
class GuidePage extends StatelessWidget {
  const GuidePage({super.key});

  static const libraryErrorTitle = 'Biblioteket kunde inte öppnas.';
  static const loadingTitle = 'Laddar guiden …';

  /// The label above the next step.
  static const nextLabel = 'Nästa steg';

  /// The button look on the next-step card.
  static const openStepLabel = 'Öppna steget';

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

  /// "7 av 18 steg klara", for screen readers.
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

  /// The ring for [phase].
  static RingData ringFor(
    GuideContent content,
    GuideController guide,
    GuidePhase phase, {
    String? currentId,
  }) {
    final steps = content.steps.stepsIn(phase.id);
    final done = guide.doneCount(steps);
    return RingData(
      value: steps.isEmpty ? 0 : done / steps.length,
      state: RingData.stateOf(
        done: done,
        total: steps.length,
        current: phase.id == currentId,
      ),
    );
  }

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
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            _ShelterLine(profile: profile),
            const SizedBox(height: 14),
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
              _SummaryCard(
                content: content,
                guide: guide,
                done: guide.doneCount(steps),
                total: steps.length,
              ),
              const SizedBox(height: 12),
              _NextCard(content: content, guide: guide),
              if (content.steps.notesFor(null).isNotEmpty) ...[
                const SectionHeader(notesHeading),
                for (final note in content.steps.notesFor(null)) ...[
                  NoteCard(note: note, library: content.library),
                  const SizedBox(height: 10),
                ],
              ],
              const SectionHeader(phasesHeading),
              for (final phase in content.steps.phases) ...[
                _PhaseTile(content: content, guide: guide, phase: phase),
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
      padding: const EdgeInsets.symmetric(horizontal: 4),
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

/// The summary: every phase as a ring, and the count of ticked steps.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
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
    final current = GuidePage.currentPhaseId(content, guide);
    final rings = PhaseRings(
      rings: [
        for (final p in content.steps.phases)
          GuidePage.ringFor(content, guide, p, currentId: current),
      ],
      labels: [for (final p in content.steps.phases) '${p.order}'],
    );
    final count = MergeSemantics(
      child: Semantics(
        label: GuidePage.totalLabel(done, total),
        excludeSemantics: true,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$done', style: numeralStyle(context, size: 64)),
              const SizedBox(height: 4),
              Text(
                'av $total steg klara',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final cheer = Text(
      GuidePage.cheer(done, total),
      style: theme.textTheme.titleMedium,
    );
    return _Card(
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Side by side when there is room; stacked on a narrow phone or
          // with large text.
          final wide =
              constraints.maxWidth >= 300 &&
              MediaQuery.textScalerOf(context).scale(10) <= 13;
          if (!wide) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: rings),
                const SizedBox(height: 18),
                count,
                const SizedBox(height: 10),
                cheer,
              ],
            );
          }
          return Row(
            children: [
              rings,
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [count, const SizedBox(height: 12), cheer],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// A plain white card that only shows information.
class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = ShelterPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(28),
        boxShadow: palette.tileShadow,
        border: dark ? Border.all(color: palette.hairline) : null,
      ),
      child: Padding(padding: const EdgeInsets.all(20), child: child),
    );
  }
}

/// The large card with the first unticked step, in guide order, and an
/// orange capsule that opens it. Once every step is ticked, a quiet note
/// takes its place.
class _NextCard extends StatelessWidget {
  const _NextCard({required this.content, required this.guide});

  final GuideContent content;
  final GuideController guide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ShelterPalette.of(context);
    final next = content.steps.steps
        .where((s) => !guide.isDone(s.id))
        .firstOrNull;
    if (next == null) {
      return _Card(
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
                  padding: const EdgeInsets.all(10),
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
                      color: palette.doneText,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    GuidePage.allDoneNote,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    final phase = content.steps.phases
        .where((p) => p.id == next.phaseId)
        .firstOrNull;
    return MergeSemantics(
      child: Tile(
        key: const ValueKey('next-step'),
        radius: 28,
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => StepDetailPage(stepId: next.id),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              GuidePage.nextLabel,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (phase != null) ...[
              const SizedBox(height: 2),
              Text(
                GuidePage.phaseTitle(phase),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(next.title, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 18),
            // Looks like a button and is the card's own tap target.
            DecoratedBox(
              decoration: ShapeDecoration(
                shape: const StadiumBorder(),
                gradient: palette.actionGradient,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          GuidePage.openStepLabel,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: palette.onAction,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.arrow_forward_rounded,
                        color: palette.onAction,
                        size: 22,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One phase as a summary tile: its ring with the phase number, its
/// title and "X av Y". The ring flies to the phase page when opened.
class _PhaseTile extends StatelessWidget {
  const _PhaseTile({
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
    final steps = content.steps.stepsIn(phase.id);
    final done = guide.doneCount(steps);
    final total = steps.length;
    final complete = total > 0 && done == total;
    final currentId = GuidePage.currentPhaseId(content, guide);
    final current = phase.id == currentId;
    final ring = GuidePage.ringFor(content, guide, phase, currentId: currentId);
    return MergeSemantics(
      child: Semantics(
        button: true,
        label: GuidePage.phaseSemantics(phase, done, total),
        child: Tile(
          key: ValueKey('phase-${phase.id}'),
          padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PhasePage(phaseId: phase.id),
            ),
          ),
          child: ExcludeSemantics(
            child: Row(
              children: [
                PhaseRingHero(
                  phaseId: phase.id,
                  child: PhaseRing(
                    data: ring,
                    size: 60,
                    stroke: 7,
                    child: complete
                        ? Icon(
                            Icons.check_rounded,
                            size: 28,
                            color: palette.doneText,
                          )
                        : MediaQuery.withClampedTextScaling(
                            maxScaleFactor: 1.2,
                            child: Text(
                              '${phase.order}',
                              style: numeralStyle(context, size: 22),
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (current) ...[_HerePill(), const SizedBox(height: 6)],
                      Text(phase.title, style: theme.textTheme.titleLarge),
                      const SizedBox(height: 2),
                      Text(
                        GuidePage.countLabel(done, total),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: complete
                              ? palette.doneText
                              : theme.colorScheme.onSurfaceVariant,
                          fontFeatures: const [
                            ...legibleFeatures,
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 28,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Fortsätt här": the orange tag on the phase to do next.
class _HerePill extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = ShelterPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.actionContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        child: Text(
          GuidePage.hereLabel,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: palette.onActionContainer),
        ),
      ),
    );
  }
}
