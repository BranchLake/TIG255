import 'package:material_ui/material_ui.dart';

import '../../ai/analyzer.dart';
import '../guide/source_format.dart';
import '../theme.dart';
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
String passageCitation(Passage p) =>
    p.pageIndex > 0 ? p.citation : '${p.sourceTitle}, ${p.sectionTitle}';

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
    // An AI answer: a violet frame, so it is never mistaken for the
    // library. The verbatim quotes inside keep the library's blue.
    return Container(
      margin: const EdgeInsets.only(right: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(6),
          topRight: Radius.circular(24),
          bottomLeft: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
        border: Border.all(color: theme.colorScheme.tertiary, width: 2.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _AiBadge(),
            const SizedBox(height: 12),
            ...children,
            const SizedBox(height: 12),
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
        Text(AskTexts.quotesHeading, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        for (final q in answer.quotes)
          _Quote(text: q.text, passage: q.passage, onOpen: onOpen),
      ],
      if (answer.paragraphs.isNotEmpty) ...[
        if (answer.explanationLabel != null) ...[
          Text(answer.explanationLabel!, style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
        ],
        for (final p in answer.paragraphs) ...[
          Text(p.text, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 6),
          _Chips(passages: p.citations, onOpen: onOpen),
          const SizedBox(height: 12),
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
    final scheme = theme.colorScheme;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.tertiary,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.auto_awesome, size: 16, color: scheme.onTertiary),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  AskTexts.aiLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onTertiary,
                  ),
                ),
              ),
            ],
          ),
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
          Icon(icon, color: theme.colorScheme.outline),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                if (message != null) ...[
                  const SizedBox(height: 4),
                  Text(message!, style: theme.textTheme.bodyMedium),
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
      spacing: 8,
      runSpacing: 4,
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
        Text(
          AskTexts.sourcesHeading,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        for (final p in passages)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              passageCitation(p),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}

class _Quote extends StatelessWidget {
  const _Quote({
    required this.text,
    required this.passage,
    required this.onOpen,
  });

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
          // Verbatim from the library: the library's blue, with a thick
          // rule like a quote in a book.
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: ShelterPalette.of(context).citation,
              borderRadius: BorderRadius.circular(16),
              border: Border(
                left: BorderSide(
                    color: ShelterPalette.of(context).citationEdge, width: 5),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Text(
              '”$text”',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: ShelterPalette.of(context).onCitation,
              ),
            ),
          ),
          const SizedBox(height: 6),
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
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          border: Border.all(color: theme.colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('”${p.text.trim()}”', style: theme.textTheme.bodySmall),
            const SizedBox(height: 6),
            SourceChip(label: passageChipLabel(p), onPressed: () => onOpen(p)),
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
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(8),
        ),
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
