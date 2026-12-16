import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../guide/step_list.dart';
import '../../storage/storage.dart';
import '../state/app_scope.dart';
import '../state/guide_controller.dart';
import '../design/path.dart';
import '../design/progress.dart';
import '../design/slab.dart';
import '../theme.dart';
import '../widgets/empty_state.dart';
import 'guide_widgets.dart';
import 'phase_page.dart';
import 'step_detail_page.dart';

/// The Guide tab: the shelter's progress card with the next step, the
/// notes for the whole guide, then the path through the five phases
/// down to the shelter door ("Stigen").
///
/// Works fully offline and without AI. Real progress only: no clock, no
/// points, nothing locked.
class GuidePage extends StatelessWidget {
  const GuidePage({super.key});

  static const libraryErrorTitle = 'Biblioteket kunde inte öppnas.';
  static const loadingTitle = 'Laddar guiden …';

  /// The label above the next step on the progress card.
  static const nextLabel = 'Nästa steg';

  /// The tag on the first phase with steps left.
  static const hereLabel = 'Fortsätt här';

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

  /// A friendly line about real progress. Never says the shelter is ready,
  /// approved or safe: only how many steps are ticked.
  static String cheer(int done, int total) {
    if (done == 0) return 'Ett steg i taget. Börja var du vill.';
    if (done >= total) return 'Alla steg är bockade.';
    final left = total - done;
    if (done * 2 >= total) return 'Mer än halvvägs! $left steg kvar.';
    return 'Bra start! $left steg kvar.';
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
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _ProgressCard(
              profile: scope.profile.value,
              content: content,
              guide: guide,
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
              const SizedBox(height: 14),
              _PhasePath(content: content, guide: guide),
            ],
          ],
        );
      },
    );
  }
}

/// The hero: the shelter at night with a light inside. A ring with the
/// steps done, the phases as splits, and a big key to the next step.
class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.profile,
    required this.content,
    required this.guide,
    required this.done,
    required this.total,
  });

  final ShelterProfile profile;
  final GuideContent? content;
  final GuideController guide;

  /// Null when the guide isn't loaded.
  final int? done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ShelterPalette.of(context);
    final places = profile.places;
    final done = this.done;
    final content = this.content;
    final loaded = done != null && total > 0 && content != null;
    final next = !loaded
        ? null
        : content.steps.steps.where((s) => !guide.isDone(s.id)).firstOrNull;
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          GuidePage.profileLine(profile),
          style: theme.textTheme.titleMedium?.copyWith(color: palette.onNight),
        ),
        if (places != null) ...[
          const SizedBox(height: 2),
          Text(
            '$places platser',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: palette.onNightVariant,
            ),
          ),
        ],
      ],
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: CustomPaint(
        painter: _NightPainter(
          progress: loaded ? done / total : 0,
          sky: palette.night,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!loaded)
                header
              else ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    MergeSemantics(
                      child: Semantics(
                        label: GuidePage.totalLabel(done, total),
                        excludeSemantics: true,
                        child: _CountRing(done: done, total: total),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          header,
                          const SizedBox(height: 10),
                          Text(
                            GuidePage.cheer(done, total),
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: palette.onNight,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                PhaseSegments(
                  segments: [
                    for (final p in content.steps.phases)
                      (
                        guide.doneCount(content.steps.stepsIn(p.id)),
                        content.steps.stepsIn(p.id).length,
                      ),
                  ],
                  track: palette.nightTrack,
                ),
                if (next != null) ...[
                  const SizedBox(height: 18),
                  _NextStepKey(step: next),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// "7 av 18" inside a ring of the same progress.
class _CountRing extends StatelessWidget {
  const _CountRing({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final palette = ShelterPalette.of(context);
    return ProgressRing(
      value: done / total,
      size: 104,
      stroke: 10,
      track: palette.nightTrack,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$done',
              style: numeralStyle(context, size: 38, color: palette.onNight),
            ),
            const SizedBox(height: 2),
            Text(
              'av $total',
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: palette.onNightVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// The big orange key to the first unticked step, in guide order.
class _NextStepKey extends StatelessWidget {
  const _NextStepKey({required this.step});

  final GuideStep step;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ShelterPalette.of(context);
    return MergeSemantics(
      child: Slab(
        key: const ValueKey('next-step'),
        color: palette.action,
        lipColor: palette.actionLip,
        radius: 20,
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => StepDetailPage(stepId: step.id),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    GuidePage.nextLabel,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: palette.onAction,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    step.title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: palette.onAction,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            DecoratedBox(
              decoration: BoxDecoration(
                color: palette.onAction,
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: 24,
                  color: palette.action,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The night sky behind the progress card: a deep blue with a warm glow
/// in the corner that grows as more of the guide is done, like a light
/// coming on in the shelter.
class _NightPainter extends CustomPainter {
  const _NightPainter({required this.progress, required this.sky});

  final double progress;
  final Color sky;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = sky);
    final c = Offset(size.width * 0.92, size.height * 0.08);
    final r = size.width * (0.45 + 0.25 * progress);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            actionOrange.withValues(alpha: 0.16 + 0.18 * progress),
            actionOrange.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    // One soft hill along the bottom: the ground over the shelter.
    canvas.drawOval(
      Rect.fromLTWH(
        -size.width * 0.2,
        size.height - 70,
        size.width * 1.4,
        size.width * 0.8,
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.035),
    );
  }

  @override
  bool shouldRepaint(_NightPainter old) =>
      old.progress != progress || old.sky != sky;
}

/// The five phases as a winding path of medallions, ending at the door.
class _PhasePath extends StatelessWidget {
  const _PhasePath({required this.content, required this.guide});

  final GuideContent content;
  final GuideController guide;

  /// The path's sway: how far right each medallion sits, as a share of
  /// the room there is.
  static const _sway = [0.0, 0.5, 1.0, 0.5, 0.0];
  static const _medallion = 84.0;

  @override
  Widget build(BuildContext context) {
    final phases = content.steps.phases;
    final all = content.steps.steps;
    final current = phases
        .where((p) {
          final s = content.steps.stepsIn(p.id);
          return guide.doneCount(s) < s.length;
        })
        .firstOrNull
        ?.id;
    return LayoutBuilder(
      builder: (context, constraints) {
        // Keep at least ~200 dp for the titles next to the medallions.
        final room = math.max(
          0.0,
          math.min(72.0, constraints.maxWidth - _medallion - 220),
        );
        double offset(int i) => room * _sway[i % _sway.length];
        double centre(int i) => offset(i) + _medallion / 2;
        final children = <Widget>[];
        for (var i = 0; i < phases.length; i++) {
          final phase = phases[i];
          final steps = content.steps.stepsIn(phase.id);
          final done = guide.doneCount(steps);
          if (i > 0) {
            final prev = content.steps.stepsIn(phases[i - 1].id);
            children.add(
              PathConnector(
                fromX: centre(i - 1),
                toX: centre(i),
                walked: guide.doneCount(prev) == prev.length && prev.isNotEmpty,
              ),
            );
          }
          children.add(
            Padding(
              padding: EdgeInsets.only(left: offset(i)),
              child: _PhaseNode(
                phase: phase,
                done: done,
                total: steps.length,
                current: phase.id == current,
              ),
            ),
          );
        }
        final allDone = guide.doneCount(all);
        final last = phases.isEmpty
            ? null
            : content.steps.stepsIn(phases.last.id);
        children.add(
          PathConnector(
            fromX: centre(phases.length - 1),
            toX: constraints.maxWidth / 2,
            walked:
                last != null &&
                last.isNotEmpty &&
                guide.doneCount(last) == last.length,
            height: 40,
          ),
        );
        children.add(_Goal(done: allDone, total: all.length));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        );
      },
    );
  }
}

/// One phase on the path: the medallion, its title and "X av Y". The
/// whole row can be pressed; the medallion sinks with it.
class _PhaseNode extends StatefulWidget {
  const _PhaseNode({
    required this.phase,
    required this.done,
    required this.total,
    required this.current,
  });

  final GuidePhase phase;
  final int done;
  final int total;
  final bool current;

  @override
  State<_PhaseNode> createState() => _PhaseNodeState();
}

class _PhaseNodeState extends State<_PhaseNode> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ShelterPalette.of(context);
    final phase = widget.phase;
    final done = widget.done;
    final total = widget.total;
    final complete = total > 0 && done == total;
    final state = complete
        ? MedallionState.done
        : (widget.current ? MedallionState.current : MedallionState.open);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: ValueKey('phase-${phase.id}'),
        borderRadius: BorderRadius.circular(48),
        onHighlightChanged: (v) => setState(() => _pressed = v),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => PhasePage(phaseId: phase.id)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Semantics(
                label: complete
                    ? 'Fas ${phase.order}, klar'
                    : 'Fas ${phase.order}',
                excludeSemantics: true,
                child: PhaseMedallion(
                  number: phase.order,
                  state: state,
                  value: total == 0 ? 0 : done / total,
                  pressed: _pressed,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.current) ...[
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: palette.actionContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          child: Text(
                            GuidePage.hereLabel,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: palette.onActionContainer,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    Text(phase.title, style: theme.textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(
                      GuidePage.countLabel(done, total),
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: complete
                            ? palette.doneText
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 30,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The end of the path: the shelter door, and how far there is left.
class _Goal extends StatelessWidget {
  const _Goal({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ShelterPalette.of(context);
    final complete = total > 0 && done >= total;
    return Column(
      children: [
        ShelterDoor(progress: total == 0 ? 0 : done / total),
        const SizedBox(height: 10),
        Text(
          complete
              ? 'Alla steg är bockade!'
              : '${total - done} steg kvar till dörren',
          style: theme.textTheme.titleLarge?.copyWith(
            color: complete ? palette.doneText : null,
          ),
          textAlign: TextAlign.center,
        ),
        if (complete) ...[
          const SizedBox(height: 6),
          Text(
            'Appen kan inte godkänna skyddsrummet. Har du frågor, '
            'kontakta en skyddsrumssakkunnig.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}
