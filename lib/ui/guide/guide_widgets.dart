import 'package:material_ui/material_ui.dart';

import '../../guide/step_list.dart';
import '../../library/library.dart';
import '../state/guide_controller.dart';
import '../widgets/source_chip.dart';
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
                    note.title,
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
            child: Text(
              'Gör först: $t',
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
        label: 'Villkor',
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1, right: 4),
              child: Icon(Icons.help_outline,
                  size: 14, color: theme.colorScheme.onSurfaceVariant),
            ),
            Expanded(child: Text(condition.text, style: style)),
          ],
        ),
      ),
    );
  }
}
