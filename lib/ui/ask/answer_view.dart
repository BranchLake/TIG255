import 'package:material_ui/material_ui.dart';

import '../../ai/analyzer.dart';
import '../../language.dart';
import '../guide/source_format.dart';
import '../widgets/source_chip.dart';

/// Opens the verbatim passage behind a citation.
typedef PassageOpener = void Function(Passage passage);

/// "Källa: SR 15 · 7:41" for a passage (unnumbered sections use the page).
String passageChipLabel(Passage p) {
  final number = p.sectionNumber?.trim() ?? '';
  final where = number.isNotEmpty
      ? number
      : p.pageIndex > 0
      ? tr('s. ${p.page}', 'p. ${p.page}')
      : p.sectionTitle; // web sources have no pages
  return '${tr('Källa', 'Source')}: ${sourceShortName(p.sourceId)} · $where';
}

/// The citation line under an answer. Web sources have no page number.
String passageCitation(Passage p) => p.pageIndex > 0
    ? p.citation
    : '${p.sourceTitle}, ${p.sectionTitle}';

abstract final class AskTexts {
  static String get aiLabel => tr('AI-genererat svar', 'AI-generated answer');
  static String get sourcesHeading => tr('Källor', 'Sources');
  static String get quotesHeading =>
      tr('Ordagrant ur källorna', 'Word for word from the sources');
  static String get conflictHeading =>
      tr('Källorna säger olika', 'The sources disagree');
  static String get nothingFoundHint => tr(
    'Appen gissar inte. Prova att formulera om frågan, eller leta i guiden.',
    'The app does not guess. Try rephrasing the question, or look in the '
        'guide.',
  );

  /// With own thoughts under it, "Appen gissar inte" would contradict them.
  static String get nothingFoundOwnHint => tr(
    'Prova att formulera om frågan, eller leta i guiden.',
    'Try rephrasing the question, or look in the guide.',
  );
  static String get offTopicHint => tr(
    'Fråga om att iordningställa ert skyddsrum, till exempel utrustning, '
        'ventilation eller vad som ska göras först.',
    'Ask about preparing your shelter, for example equipment, ventilation '
        'or what to do first.',
  );
  static String get refusedHeading => tr(
    'Det här kan appen inte hjälpa till med',
    'The app cannot help with this',
  );
  static String get refusedSources =>
      tr('Läs mer i källorna', 'Read more in the sources');

  // Headings and caveats the app shows around the answer. The Swedish
  // [AnswerTexts] (in the answer's own text) stay as they are.
  static String get fromSources => tr(AnswerTexts.fromSources, 'From the sources');
  static String get ownThoughtsHeading =>
      tr(AnswerTexts.ownThoughtsHeading, "The AI's own thoughts");
  static String get ownThoughtsCaveat => tr(
    AnswerTexts.ownThoughtsCaveat,
    'Not from the official sources. Check with a shelter expert if needed.',
  );
  static String get ideasHeading =>
      tr(AnswerTexts.ideasHeading, 'Ideas from the AI');
  static String get ideasCaveat => tr(
    AnswerTexts.ideasCaveat,
    'Stopgaps and ideas from the AI – not from the official sources, and '
        'they do not replace approved equipment.',
  );
  static String get photoChecksHeading =>
      tr(AnswerTexts.photoChecksHeading, 'What the photo shows');
  static String get photoChecksCaveat => tr(
    AnswerTexts.photoChecksCaveat,
    "The AI's assessment of the photo, not an inspection. Check on site "
        'yourself.',
  );
  static String photoCheckStatus(PhotoCheckStatus s) => switch (s) {
    PhotoCheckStatus.looksSo => tr(AnswerTexts.looksSo, 'Looks so'),
    PhotoCheckStatus.looksNot => tr(AnswerTexts.looksNot, 'Does not look so'),
    PhotoCheckStatus.notVisible => tr(
      AnswerTexts.notVisible,
      'Not visible in the photo',
    ),
  };

  /// The app's fixed Swedish [AnswerTexts] in the answer (guardrails and
  /// safety notices), shown in the app's language. Only the display
  /// changes: the answer, its history and what the AI gets stay Swedish.
  /// Any other text (from the AI or unknown) is returned as it is.
  static String fixed(String text) => isEnglish ? (_fixedEn[text] ?? text) : text;

  static const _fixedEn = {
    AnswerTexts.nothingFound: 'Found nothing in the sources',
    AnswerTexts.offTopic: 'I cannot answer that here',
    AnswerTexts.noVerdict:
        'The app cannot judge whether a shelter is approved or safe. Turn '
        'to a certified shelter expert for an assessment.',
    AnswerTexts.structuralReferral:
        'The app gives no instructions for changes to the shelter\'s '
        'structure. Turn to a certified shelter expert.',
    AnswerTexts.plainLanguageLabel: 'Explanation in plain language:',
    AnswerTexts.conflict:
        'The sources disagree or are unclear here. Both sections are shown, '
        'and the app does not choose between them.',
    AnswerTexts.combustionWarning:
        'Never use a barbecue, gas stove, paraffin, candles, a generator or '
        'any other combustion in a closed shelter: it causes a risk of '
        'carbon monoxide poisoning and fire.',
    AnswerTexts.hazardRemoved:
        'The app suggests no chemical mixtures, no work on electrical '
        'installations and no own measures on the shelter\'s filters, '
        'valves, air intakes, ventilation or gas-tight door beyond checking, '
        'cleaning or replacing them according to the manual. Read the '
        'sources or ask a shelter expert.',
    AnswerTexts.doorSealStopgap:
        'A temporary seal, for example with a damp piece of cloth, does not '
        'restore the gas-tightness of the shelter door. A damaged gasket '
        'must be replaced according to the manual and never removed. Ask a '
        'shelter expert.',
  };

  static String versionStamp(String version) => tr(
    AnswerTexts.versionStamp(version),
    'Library version $version',
  );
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
          title: AskTexts.fixed(AnswerTexts.nothingFound),
          message: answer.ownThoughts.isEmpty && answer.ideas.isEmpty
              ? AskTexts.nothingFoundHint
              : AskTexts.nothingFoundOwnHint,
        ),
        if (answer.ownThoughts.isNotEmpty || answer.ideas.isNotEmpty)
          const SizedBox(height: 4),
        if (answer.ownThoughts.isNotEmpty)
          _AiSection.ownThoughts(answer.ownThoughts),
        if (answer.ideas.isNotEmpty) _AiSection.ideas(answer.ideas),
        for (final n in answer.notices) _Notice(text: n),
      ],
      AnswerStatus.offTopic => [
        _StatusHeader(
          icon: Icons.block,
          title: AskTexts.fixed(answer.text),
          message: AskTexts.offTopicHint,
        ),
      ],
      AnswerStatus.refusedStructural => _refused(context),
    };
    return Card(
      margin: EdgeInsets.zero,
      color: theme.colorScheme.surfaceContainerLow,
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
              AskTexts.versionStamp(answer.libraryVersion),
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
      if (answer.photoChecks.isNotEmpty)
        _PhotoChecks(checks: answer.photoChecks, onOpen: onOpen),
      if (answer.quotes.isNotEmpty) ...[
        Text(AskTexts.quotesHeading, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        for (final q in answer.quotes)
          _Quote(text: q.text, passage: q.passage, onOpen: onOpen),
      ],
      if (answer.paragraphs.isNotEmpty) ...[
        Text(
          answer.explanationLabel == null
              ? AskTexts.fromSources
              : AskTexts.fixed(answer.explanationLabel!),
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        for (final p in answer.paragraphs) ...[
          Text(p.text, style: theme.textTheme.bodyMedium?.copyWith(height: 1.4)),
          const SizedBox(height: 6),
          _Chips(passages: p.citations, onOpen: onOpen),
          const SizedBox(height: 12),
        ],
      ],
      if (answer.conflict != null)
        _Conflict(conflict: answer.conflict!, onOpen: onOpen),
      if (answer.ownThoughts.isNotEmpty)
        _AiSection.ownThoughts(answer.ownThoughts),
      if (answer.ideas.isNotEmpty) _AiSection.ideas(answer.ideas),
      for (final n in answer.notices) _Notice(text: n),
      _SourcesList(passages: answer.sources, onOpen: onOpen),
    ];
  }

  List<Widget> _refused(BuildContext context) {
    final notices = answer.notices.isEmpty
        ? const [AnswerTexts.structuralReferral]
        : answer.notices;
    return [
      _StatusHeader(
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
    return Row(
      children: [
        Icon(Icons.auto_awesome, size: 16, color: theme.colorScheme.primary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            AskTexts.aiLabel,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ),
      ],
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
          Container(
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: theme.colorScheme.primary, width: 3),
              ),
            ),
            padding: const EdgeInsets.only(left: 12),
            child: Text('”$text”', style: theme.textTheme.bodyMedium),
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
          Text(AskTexts.fixed(AnswerTexts.conflict), style: theme.textTheme.bodyMedium),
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

/// The model's uncited words, in a separate box with its own heading and
/// caveat, so they can't be mistaken for the sourced answer: "AI:ns egna
/// tankar", or the Idéläge ideas "Idéer från AI:n".
class _AiSection extends StatelessWidget {
  const _AiSection.ownThoughts(this.items)
    : ideaStyle = false,
      super(key: const ValueKey('own-thoughts'));

  const _AiSection.ideas(this.items)
    : ideaStyle = true,
      super(key: const ValueKey('ai-ideas'));

  final List<String> items;
  final bool ideaStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final on = ideaStyle ? scheme.onSurface : scheme.onTertiaryContainer;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: ideaStyle
              ? scheme.surfaceContainerHighest
              : scheme.tertiaryContainer,
          border: ideaStyle
              ? Border.all(color: scheme.tertiary, width: 1.5)
              : null,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  ideaStyle
                      ? Icons.lightbulb_outline
                      : Icons.psychology_alt_outlined,
                  size: 20,
                  color: ideaStyle ? scheme.tertiary : on,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ideaStyle
                        ? AskTexts.ideasHeading
                        : AskTexts.ownThoughtsHeading,
                    style: theme.textTheme.titleSmall?.copyWith(color: on),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              ideaStyle
                  ? AskTexts.ideasCaveat
                  : AskTexts.ownThoughtsCaveat,
              style: theme.textTheme.bodySmall?.copyWith(
                color: on,
                fontStyle: FontStyle.italic,
              ),
            ),
            for (final t in items) ...[
              const SizedBox(height: 8),
              Text(
                ideaStyle ? '• $t' : t,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: on,
                  height: 1.4,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Vad fotot visar": one row per requirement the photo can show, with a
/// status chip, what the photo shows and the requirement's sources. It is
/// the AI's reading of the photo, never a verdict on the shelter.
class _PhotoChecks extends StatelessWidget {
  const _PhotoChecks({required this.checks, required this.onOpen})
    : super(key: const ValueKey('photo-checks'));

  final List<PhotoCheck> checks;
  final PassageOpener onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.photo_camera_outlined, size: 20, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AskTexts.photoChecksHeading,
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            AskTexts.photoChecksCaveat,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontStyle: FontStyle.italic,
            ),
          ),
          for (final (i, c) in checks.indexed) ...[
            const SizedBox(height: 8),
            Container(
              key: ValueKey('photo-check-$i'),
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(color: scheme.outlineVariant),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.point, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 6),
                  _StatusChip(status: c.status),
                  const SizedBox(height: 6),
                  Text(
                    c.observation,
                    style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                  ),
                  const SizedBox(height: 6),
                  _Chips(passages: c.citations, onOpen: onOpen),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final PhotoCheckStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (icon, color) = switch (status) {
      PhotoCheckStatus.looksSo => (Icons.check_circle_outline, scheme.primary),
      PhotoCheckStatus.looksNot => (Icons.cancel_outlined, scheme.error),
      PhotoCheckStatus.notVisible => (Icons.help_outline, scheme.outline),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              AskTexts.photoCheckStatus(status),
              style: theme.textTheme.labelMedium?.copyWith(color: color),
            ),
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
                AskTexts.fixed(text),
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
