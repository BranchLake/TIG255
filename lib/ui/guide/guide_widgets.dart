import 'package:material_ui/material_ui.dart';

import '../../agent/detail_steps.dart';
import '../../ai/analyzer.dart';
import '../../guide/step_list.dart';
import '../../library/library.dart';
import '../state/guide_controller.dart';
import '../theme.dart';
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

/// Ticks or unticks [step], and tells the user if it couldn't be saved.
void toggleStep(BuildContext context, GuideController guide, GuideStep step,
    bool done) {
  if (!guide.setDone(step.id, done)) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Bocken kunde inte sparas. Försök igen.'),
    ));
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
            tooltip: 'Visa alla källor',
            side: BorderSide(
                color: ShelterPalette.of(context).cardEdge, width: 2),
            shape: KeycapBorder(
              side: BorderSide(
                  color: ShelterPalette.of(context).cardEdge, width: 2),
              radius: 14,
              lip: 3,
              lipColor: ShelterPalette.of(context).cardLip,
            ),
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 9),
            onPressed: widget.onMore ?? () => setState(() => _expanded = true),
          ),
      ],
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
    // Flat: a note informs, it can't be ticked.
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.push_pin_rounded, size: 20, color: scheme.secondary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    note.title,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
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
          if (!guide.isDone(id)) steps.step(id)?.title ?? id,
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
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1, right: 4),
                  child: Icon(Icons.low_priority,
                      size: 16, color: theme.colorScheme.onSurfaceVariant),
                ),
                Expanded(
                  child: Text(
                    'Gör först: $t',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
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
        label: 'Villkor',
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1, right: 4),
              child: Icon(Icons.help_outline,
                  size: 16, color: theme.colorScheme.onSurfaceVariant),
            ),
            Expanded(child: Text(condition.text, style: style)),
          ],
        ),
      ),
    );
  }
}


// ------------------------------------------------------ AI detail steps

abstract final class DetailTexts {
  static const button = 'Visa detaljsteg (AI)';
  static const label = 'AI-genererad detalj';
  static const heading = 'Detaljsteg (AI)';
  static const loading = 'Läser källorna …';
  static const retry = 'Försök igen';
  static const none = 'Inga detaljsteg i källorna';
  static const noAi =
      'AI är inte tillgänglig just nu, så detaljsteg kan inte skapas. '
      'Steget ovan fungerar som vanligt.';
  static const disclaimer =
      'Detaljerna är AI-genererade ur källorna och ersätter inte steget. '
      'De räknas inte som klara.';
}

/// A chunky violet key for actions that ask the AI.
ButtonStyle aiButtonStyle(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  final side = BorderSide(color: scheme.tertiary, width: 2);
  return ButtonStyle(
    backgroundColor: WidgetStatePropertyAll(scheme.tertiaryContainer),
    foregroundColor: WidgetStatePropertyAll(scheme.onTertiaryContainer),
    iconColor: WidgetStatePropertyAll(scheme.tertiary),
    side: WidgetStatePropertyAll(side),
    shape: WidgetStateProperty.resolveWith((states) => KeycapBorder(
          side: side,
          radius: 16,
          lip: states.contains(WidgetState.pressed) ? 1 : 4,
        )),
  );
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
          // AI is violet: the key that asks the AI is violet too.
          child: OutlinedButton.icon(
            key: const ValueKey('show-details'),
            style: aiButtonStyle(context),
            onPressed: _load,
            icon: const Icon(Icons.auto_awesome_outlined),
            label: const Text(DetailTexts.button),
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
                child: const Text(DetailTexts.retry),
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
            Text(DetailTexts.heading,
                style: theme.textTheme.titleMedium
                    ?.copyWith(color: scheme.tertiary)),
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
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: scheme.tertiaryContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: scheme.onTertiaryContainer),
          child: child,
        ),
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
    // AI is violet: a tinted panel with a violet rule on the left, so it
    // never looks like a library step.
    return Container(
      key: const ValueKey('detail-step'),
      width: double.infinity,
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(20),
        border: Border(left: BorderSide(color: scheme.tertiary, width: 6)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome, size: 16, color: scheme.tertiary),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  DetailTexts.label,
                  style: theme.textTheme.labelLarge
                      ?.copyWith(color: scheme.tertiary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(detail.text,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: scheme.onTertiaryContainer)),
          const SizedBox(height: 8),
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
