import 'package:material_ui/material_ui.dart';

import '../../agent/detail_steps.dart';
import '../../ai/analyzer.dart';
import '../../guide/step_list.dart';
import '../../language.dart';
import '../../library/library.dart';
import '../motion/haptics.dart';
import '../motion/motion.dart';
import '../motion/reduced_motion.dart';
import '../state/guide_controller.dart';
import '../widgets/source_chip.dart';
import '../ask/answer_view.dart' show passageChipLabel;
import 'library_lookup.dart';
import 'source_format.dart';
import 'source_passage_page.dart';

/// Opens the quoted passage of [sectionId].
void openSourcePassage(
  BuildContext context,
  LibraryRepository library,
  String sectionId,
) {
  Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => SourcePassagePage(library: library, sectionId: sectionId),
  ));
}

/// True when every step of [phaseId] is ticked. A phase without steps is
/// never complete.
bool isPhaseComplete(GuideController guide, String phaseId) {
  final steps = guide.content?.steps.stepsIn(phaseId) ?? const <GuideStep>[];
  return steps.isNotEmpty && guide.doneCount(steps) == steps.length;
}

/// The message when the last step of a phase is ticked. It only says the
/// steps are ticked, never that the shelter is ready or approved.
String get phaseCompleteMessage => tr('Fasen är klar. Alla steg är bockade.',
    'Phase complete. All steps are ticked.');

/// Ticks or unticks [step], and tells the user if it couldn't be saved.
///
/// A tick gives a selection haptic. Ticking the last step of a phase is
/// the phase-complete moment instead: a medium haptic and a short
/// SnackBar, once per transition to complete. Unticking is quiet.
void toggleStep(BuildContext context, GuideController guide, GuideStep step,
    bool done) {
  final wasComplete = isPhaseComplete(guide, step.phaseId);
  if (!guide.setDone(step.id, done)) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(tr('Bocken kunde inte sparas. Försök igen.',
          'The tick could not be saved. Try again.')),
    ));
    return;
  }
  if (!done) return;
  if (!wasComplete && isPhaseComplete(guide, step.phaseId)) {
    Haptics.medium();
    final scheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        key: const ValueKey('phase-complete-snack'),
        duration: const Duration(seconds: 3),
        content: Row(
          children: [
            Icon(Icons.check_circle, color: scheme.inversePrimary),
            const SizedBox(width: 12),
            Expanded(child: Text(phaseCompleteMessage)),
          ],
        ),
      ));
  } else {
    Haptics.selection();
  }
}

/// Source chips for [sourceIds]: the primary source, then either all the
/// others ([showAll]) or a short "+N källor".
///
/// Tapping "+N källor" calls [onMore], or shows all chips when [onMore]
/// is null.
class SourceChips extends StatefulWidget {
  const SourceChips({
    super.key,
    required this.library,
    required this.sourceIds,
    this.showAll = false,
    this.onMore,
  });

  final LibraryRepository library;
  final List<String> sourceIds;
  final bool showAll;
  final VoidCallback? onMore;

  @override
  State<SourceChips> createState() => _SourceChipsState();
}

class _SourceChipsState extends State<SourceChips> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final ids = widget.sourceIds;
    if (ids.isEmpty) return const SizedBox.shrink();
    final all = widget.showAll || _expanded;
    final shown = all ? ids : [ids.first];
    final hidden = ids.length - shown.length;
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final id in shown)
          SourceChip(
            label: sourceChipLabel(id, widget.library.sectionOrNull(id)),
            onPressed: () => openSourcePassage(context, widget.library, id),
          ),
        if (hidden > 0)
          ActionChip(
            label: Text(moreSourcesLabel(hidden)),
            labelStyle: Theme.of(context).textTheme.labelMedium,
            tooltip: tr('Visa alla källor', 'Show all sources'),
            visualDensity: VisualDensity.compact,
            shape: const StadiumBorder(),
            side: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant),
            onPressed: widget.onMore ?? () => setState(() => _expanded = true),
          ),
      ],
    );
  }
}

/// "Skanna skyddsrummet" at the top of the Guide tab: opens the guided
/// live scan. The scan only compares with the library; it never ticks a
/// step.
class ScanShelterCard extends StatelessWidget {
  const ScanShelterCard({super.key, required this.onTap});

  final VoidCallback onTap;

  static String get title => tr('Skanna skyddsrummet', 'Scan the shelter');
  static String get subtitle => tr(
      'Filma rummet så hittar appen utrustningen',
      'Film the room and the app finds the equipment');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      key: const ValueKey('guide-scan'),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
        leading: Icon(Icons.videocam_outlined,
            size: 32, color: theme.colorScheme.primary),
        title: Text(title, style: theme.textTheme.titleMedium),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

/// A sourced note that is not a step: no checkbox, no progress.
class NoteCard extends StatelessWidget {
  const NoteCard({super.key, required this.note, required this.library});

  final GuideNote note;
  final LibraryRepository library;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: scheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info, size: 20, color: scheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    note.displayTitle,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 6),
                  SourceChips(library: library, sourceIds: note.sourceIds),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Gör först: `titel`" for each dependency of [step] that isn't ticked.
/// A hint only: it never locks anything.
class DependsOnHint extends StatelessWidget {
  const DependsOnHint({
    super.key,
    required this.step,
    required this.steps,
    required this.guide,
  });

  final GuideStep step;
  final StepList steps;
  final GuideController guide;

  /// The titles of [step]'s dependencies that aren't done yet.
  static List<String> pending(
          GuideStep step, StepList steps, GuideController guide) =>
      [
        for (final id in step.dependsOn)
          if (!guide.isDone(id)) steps.step(id)?.displayTitle ?? id,
      ];

  @override
  Widget build(BuildContext context) {
    final titles = pending(step, steps, guide);
    if (titles.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final t in titles)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              tr('Gör först: $t', 'Do first: $t'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

/// When the step applies. A condition, not a requirement.
class ConditionText extends StatelessWidget {
  const ConditionText({super.key, required this.condition});

  final StepCondition condition;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontStyle: FontStyle.italic,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Semantics(
        label: tr('Villkor', 'Condition'),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1, right: 4),
              child: Icon(Icons.help_outline,
                  size: 14, color: theme.colorScheme.onSurfaceVariant),
            ),
            Expanded(child: Text(condition.displayText, style: style)),
          ],
        ),
      ),
    );
  }
}


// ------------------------------------------------------ AI detail steps

abstract final class DetailTexts {
  static String get button =>
      tr('Visa detaljsteg (AI)', 'Show detail steps (AI)');
  static String get label => tr('AI-genererad detalj', 'AI-generated detail');
  static String get heading => tr('Detaljsteg (AI)', 'Detail steps (AI)');
  static String get loading =>
      tr('Läser källorna …', 'Reading the sources …');
  static String get retry => tr('Försök igen', 'Try again');
  static String get none =>
      tr('Inga detaljsteg i källorna', 'No detail steps in the sources');
  static String get noAi => tr(
      'AI är inte tillgänglig just nu, så detaljsteg kan inte skapas. '
          'Steget ovan fungerar som vanligt.',
      'AI is not available right now, so detail steps cannot be made. '
          'The step above works as usual.');
  static String get disclaimer => tr(
      'Detaljerna är AI-genererade ur källorna och ersätter inte steget. '
          'De räknas inte som klara.',
      'The details are AI-generated from the sources and do not replace the '
          'step. They do not count as done.');
}

/// Detail steps generated this session, per library step id.
abstract final class DetailStepCache {
  static final _steps = <String, List<DetailStep>>{};

  static List<DetailStep>? of(String stepId) => _steps[stepId];
  static void put(String stepId, List<DetailStep> steps) =>
      _steps[stepId] = steps;

  /// For tests.
  static void clear() => _steps.clear();
}

enum _DetailState { idle, loading, done, error, noAi }

/// "Visa detaljsteg (AI)" and the generated detail steps (README §2,
/// rules 1-4). The steps have no checkbox, never count as progress and
/// never go into the QR code.
class DetailStepsSection extends StatefulWidget {
  const DetailStepsSection({
    super.key,
    required this.step,
    required this.library,
    required this.analyzer,
  });

  final GuideStep step;
  final LibraryRepository library;
  final Analyzer? analyzer;

  @override
  State<DetailStepsSection> createState() => _DetailStepsSectionState();
}

class _DetailStepsSectionState extends State<DetailStepsSection> {
  late _DetailState _state;
  List<DetailStep> _steps = const [];
  String _message = DetailTexts.noAi;

  @override
  void initState() {
    super.initState();
    final cached = DetailStepCache.of(widget.step.id);
    _state = cached == null ? _DetailState.idle : _DetailState.done;
    _steps = cached ?? const [];
  }

  Future<void> _load() async {
    final generator = DetailStepGenerator.fromAnalyzer(widget.analyzer);
    if (generator == null) {
      setState(() {
        _message = DetailTexts.noAi;
        _state = _DetailState.noAi;
      });
      return;
    }
    setState(() => _state = _DetailState.loading);
    try {
      final availability = await widget.analyzer!.availability();
      if (!availability.isAvailable) {
        if (!mounted) return;
        setState(() {
          _message = availability.reason ?? DetailTexts.noAi;
          _state = _DetailState.noAi;
        });
        return;
      }
      final steps = await generator.generate(widget.step);
      DetailStepCache.put(widget.step.id, steps);
      if (!mounted) return;
      setState(() {
        _steps = steps;
        _state = _DetailState.done;
      });
    } on AiException catch (e) {
      if (!mounted) return;
      setState(() {
        _message = e.message;
        _state = _DetailState.error;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _message = const AiException(AiErrorKind.badResponse).message;
        _state = _DetailState.error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    switch (_state) {
      case _DetailState.idle:
        return Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const ValueKey('show-details'),
            onPressed: _load,
            icon: const Icon(Icons.auto_awesome_outlined),
            label: Text(DetailTexts.button),
          ),
        );
      case _DetailState.loading:
        return _panel(
          scheme,
          Row(
            children: [
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 12),
              Text(DetailTexts.loading, style: theme.textTheme.bodyMedium),
            ],
          ),
        );
      case _DetailState.noAi:
        return _panel(
          scheme,
          Text(_message, key: const ValueKey('detail-notice')),
        );
      case _DetailState.error:
        return _panel(
          scheme,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_message, key: const ValueKey('detail-error')),
              const SizedBox(height: 8),
              OutlinedButton(
                key: const ValueKey('detail-retry'),
                onPressed: _load,
                child: Text(DetailTexts.retry),
              ),
            ],
          ),
        );
      case _DetailState.done:
        if (_steps.isEmpty) {
          return _panel(
            scheme,
            Text(DetailTexts.none, key: const ValueKey('detail-none')),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(DetailTexts.heading, style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              DetailTexts.disclaimer,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            for (final d in _steps)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: DetailStepCard(
                  detail: d,
                  onOpen: (p) =>
                      openSourcePassage(context, widget.library, p.sectionId),
                ),
              ),
          ],
        );
    }
  }

  Widget _panel(ColorScheme scheme, Widget child) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: scheme.tertiaryContainer.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(12),
        ),
        child: child,
      );
}

/// One AI detail step: tinted, dashed-look border, marked "AI-genererad
/// detalj", with source chips and no checkbox.
class DetailStepCard extends StatelessWidget {
  const DetailStepCard({super.key, required this.detail, required this.onOpen});

  final DetailStep detail;
  final void Function(Passage passage) onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      key: const ValueKey('detail-step'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.tertiary.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome, size: 14, color: scheme.tertiary),
              const SizedBox(width: 4),
              Text(
                DetailTexts.label,
                style: theme.textTheme.labelMedium
                    ?.copyWith(color: scheme.tertiary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(detail.text, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final p in detail.citations)
                SourceChip(
                  label: passageChipLabel(p),
                  onPressed: () => onOpen(p),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A check badge that pops in (scale with a small overshoot, 400 ms) when
/// [complete] turns true, and shrinks away quietly when it turns false.
/// Shown at once, without a pop, when a screen opens on a complete phase.
class PhaseCompleteBadge extends StatelessWidget {
  const PhaseCompleteBadge({super.key, required this.complete, this.size = 22});

  final bool complete;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      excluding: !complete,
      child: AnimatedScale(
        scale: complete ? 1 : 0,
        duration:
            motionDuration(context, complete ? Motion.celebrate : Motion.tick),
        curve: complete ? Motion.pop : Motion.exit,
        child: Icon(
          Icons.check_circle,
          size: size,
          color: scheme.primary,
          semanticLabel: tr('Fasen är klar', 'Phase complete'),
        ),
      ),
    );
  }
}
