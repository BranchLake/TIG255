import 'package:material_ui/material_ui.dart';

import '../../ai/analyzer.dart';
import '../guide/source_format.dart';
import '../theme/shelter_theme.dart';
import '../widgets/ruled_panel.dart';
import '../widgets/source_chip.dart';

/// Opens the verbatim passage behind a citation.
typedef PassageOpener = void Function(Passage passage);

/// "Källa: SR 15 · 7:41" for a passage (unnumbered sections use the page).
String passageChipLabel(Passage p) {
  final number = p.sectionNumber?.trim() ?? '';
  final where = number.isNotEmpty
      ? number
      : p.pageIndex > 0
      ? 's. ${p.page}'
      : p.sectionTitle; // web sources have no pages
  return 'Källa: ${sourceShortName(p.sourceId)} · $where';
}

/// The citation line under an answer. Web sources have no page number.
String passageCitation(Passage p) => p.pageIndex > 0
    ? p.citation
    : '${p.sourceTitle}, ${p.sectionTitle}';

abstract final class AskTexts {
  static const aiLabel = 'AI-genererat svar';
  static const sourcesHeading = 'Källor';
  static const quotesHeading = 'Ordagrant ur källorna';
  static const conflictHeading = 'Källorna säger olika';
  static const nothingFoundHint =
      'Appen gissar inte. Prova att formulera om frågan, eller leta i guiden.';
  static const offTopicHint =
      'Fråga om att iordningställa ert skyddsrum, till exempel utrustning, '
      'ventilation eller vad som ska göras först.';
  static const refusedHeading = 'Det här kan appen inte hjälpa till med';
  static const refusedSources = 'Läs mer i källorna';
}

/// One answer from `Fråga källorna`, in a card under the question.
class AnswerView extends StatelessWidget {
  const AnswerView({super.key, required this.answer, required this.onOpen});

  final AgentAnswer answer;
  final PassageOpener onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final children = switch (answer.status) {
      AnswerStatus.answered => _answered(context),
      AnswerStatus.nothingFound => [
        _StatusHeader(
          icon: Icons.search_off,
          title: answer.text,
          message: AskTexts.nothingFoundHint,
        ),
      ],
      AnswerStatus.offTopic => [
        _StatusHeader(
          icon: Icons.block,
          title: answer.text,
          message: AskTexts.offTopicHint,
        ),
      ],
      AnswerStatus.refusedStructural => _refused(context),
    };
    // The whole answer is AI output: a violet edge along the card. Quotes
    // inside it keep the blue library rule.
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.card),
        side: BorderSide(color: theme.colorScheme.tertiary.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(Space.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _AiBadge(),
            const SizedBox(height: Space.l),
            ...children,
            const SizedBox(height: Space.s),
            Text(
              answer.versionStamp,
              key: const ValueKey('version-stamp'),
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _answered(BuildContext context) {
    final theme = Theme.of(context);
    return [
      if (answer.quotes.isNotEmpty) ...[
        Text(AskTexts.quotesHeading, style: theme.textTheme.titleMedium),
        const SizedBox(height: Space.s),
        for (final q in answer.quotes)
          _Quote(text: q.text, passage: q.passage, onOpen: onOpen),
      ],
      if (answer.paragraphs.isNotEmpty) ...[
        if (answer.explanationLabel != null) ...[
          Text(answer.explanationLabel!, style: theme.textTheme.titleMedium),
          const SizedBox(height: Space.s),
        ],
        for (final p in answer.paragraphs) ...[
          Text(p.text, style: theme.textTheme.bodyLarge),
          const SizedBox(height: Space.xs),
          _Chips(passages: p.citations, onOpen: onOpen),
          const SizedBox(height: Space.m),
        ],
      ],
      if (answer.conflict != null)
        _Conflict(conflict: answer.conflict!, onOpen: onOpen),
      for (final n in answer.notices) _Notice(text: n),
      _SourcesList(passages: answer.sources, onOpen: onOpen),
    ];
  }

  List<Widget> _refused(BuildContext context) {
    final notices = answer.notices.isEmpty
        ? const [AnswerTexts.structuralReferral]
        : answer.notices;
    return [
      const _StatusHeader(
        icon: Icons.engineering_outlined,
        title: AskTexts.refusedHeading,
      ),
      for (final n in notices) _Notice(text: n),
      if (answer.sources.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(
          AskTexts.refusedSources,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        _Chips(passages: answer.sources, onOpen: onOpen),
      ],
    ];
  }
}

class _AiBadge extends StatelessWidget {
  const _AiBadge();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.colorScheme;
    // A tag, not a heading: it marks the whole card as AI output.
    return DecoratedBox(
      decoration: BoxDecoration(
        color: s.tertiaryContainer,
        borderRadius: BorderRadius.circular(Radii.chip),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: Space.m - 2, vertical: Space.xs + 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_awesome, size: 16, color: s.onTertiaryContainer),
            const SizedBox(width: Space.s - 2),
            Flexible(
              child: Text(
                AskTexts.aiLabel,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: s.onTertiaryContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusHeader extends StatelessWidget {
  const _StatusHeader({required this.icon, required this.title, this.message});

  final IconData icon;
  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                if (message != null) ...[
                  const SizedBox(height: 4),
                  Text(message!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      )),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips({required this.passages, required this.onOpen});

  final List<Passage> passages;
  final PassageOpener onOpen;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: Space.s,
      runSpacing: 0,
      children: [
        for (final p in passages)
          SourceChip(label: passageChipLabel(p), onPressed: () => onOpen(p)),
      ],
    );
  }
}

class _SourcesList extends StatelessWidget {
  const _SourcesList({required this.passages, required this.onOpen});

  final List<Passage> passages;
  final PassageOpener onOpen;

  @override
  Widget build(BuildContext context) {
    if (passages.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: Space.xl),
        Text(
          AskTexts.sourcesHeading,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: Space.xs),
        for (final p in passages)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.xs),
            child: Text(
              passageCitation(p),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
      ],
    );
  }
}

class _Quote extends StatelessWidget {
  const _Quote({required this.text, required this.passage, required this.onOpen});

  final String text;
  final Passage passage;
  final PassageOpener onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RuledPanel(
            voice: PanelVoice.library,
            filled: false,
            child: Text('”$text”',
                style: theme.textTheme.bodyLarge
                    ?.copyWith(fontStyle: FontStyle.italic)),
          ),
          const SizedBox(height: Space.xs),
          _Chips(passages: [passage], onOpen: onOpen),
        ],
      ),
    );
  }
}

class _Conflict extends StatelessWidget {
  const _Conflict({required this.conflict, required this.onOpen});

  final SourceConflict conflict;
  final PassageOpener onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget side(Passage p) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(Space.s),
        decoration: BoxDecoration(
          border: Border.all(color: theme.colorScheme.outline),
          borderRadius: BorderRadius.circular(Radii.chip),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('”${p.text.trim()}”', style: theme.textTheme.bodySmall),
            const SizedBox(height: 6),
            SourceChip(
              label: passageChipLabel(p),
              onPressed: () => onOpen(p),
            ),
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.compare_arrows, color: theme.colorScheme.error),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AskTexts.conflictHeading,
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(AnswerTexts.conflict, style: theme.textTheme.bodyMedium),
          if (conflict.description != null) ...[
            const SizedBox(height: 4),
            Text(conflict.description!, style: theme.textTheme.bodyMedium),
          ],
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              side(conflict.first),
              const SizedBox(width: 8),
              side(conflict.second),
            ],
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.m),
      child: RuledPanel(
        voice: PanelVoice.app,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.info_outline,
              size: 20,
              color: theme.colorScheme.onSecondaryContainer,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSecondaryContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
