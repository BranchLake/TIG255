import 'package:material_ui/material_ui.dart';

import '../../agent/clarify.dart';
import '../../agent/prompt_budget.dart';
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
  static String get stepsHeading => tr('Gör så här', 'Do this');
  static String get addPhoto => tr('Lägg till foto', 'Add photo');

  /// Over the two passages, which are under "Källor".
  static String get conflictNote => tr(
    'Appen väljer inte åt dig. Läs båda under Källor.',
    'The app does not choose for you. Read both under Sources.',
  );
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
  /// The app's fixed Swedish [AnswerTexts] in the answer (guardrails and
  /// safety notices), shown in the app's language. Only the display
  /// changes: the answer, its history and what the AI gets stay Swedish.
  /// Any other text (from the AI or unknown) is returned as it is.
  static String fixed(String text) => isEnglish ? (_fixedEn[text] ?? text) : text;

  static const _fixedEn = {
    AnswerTexts.nothingFound: 'Found nothing in the sources',
    AnswerTexts.compareSteps:
        'The AI may have misread the source. Compare with the instructions '
        'that belong to the equipment before you start.',
    AnswerTexts.stepsNotInSources:
        'The sources do not describe every step. Follow the instructions '
        'that belong to the equipment, or ask a shelter expert.',
    Clarify.filter:
        'There are several kinds of filter: FAG filters, gas and smoke '
        'filters, and sand filters. Can you see which one you have? Look '
        'for a label. Write what it says, or send a picture, and I can help '
        'you further.',
    Clarify.valve:
        'There are several kinds of valve, for example overpressure valves '
        'and blast valves. Can you see which one you have? Look for a label. '
        'Write what it says, or send a picture, and I can help you further.',
    AnswerTexts.askForModel:
        'Can you see which type or model it is? Write it, or send a '
        'picture, and I can help you further.',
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
  const AnswerView({
    super.key,
    required this.answer,
    required this.onOpen,
    this.onAddPhoto,
  });

  final AgentAnswer answer;
  final PassageOpener onOpen;

  /// Attaches a photo to the next question. Null: no button, for example
  /// under an older answer.
  final VoidCallback? onAddPhoto;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final children = switch (answer.status) {
      AnswerStatus.answered => _answered(context),
      AnswerStatus.needsInfo => [
        for (final n in answer.notices) _Notice(text: n),
        ..._followUp(),
      ],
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
        ..._followUp(),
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

  List<Widget> _followUp() => [
    if (answer.followUp case final question?)
      _FollowUp(text: question, onAddPhoto: onAddPhoto),
  ];

  /// The reply first, in plain words. Quotes, disagreeing passages and
  /// citations wait under "Källor", one tap away.
  List<Widget> _answered(BuildContext context) {
    final theme = Theme.of(context);
    final body = theme.textTheme.bodyLarge?.copyWith(height: 1.45);
    return [
      for (final p in answer.paragraphs) ...[
        Text(p.text, style: body),
        const SizedBox(height: 12),
      ],
      if (answer.steps.isNotEmpty) ...[
        Text(AskTexts.stepsHeading, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final (i, s) in answer.steps.indexed)
          _Step(number: i + 1, text: s.text, style: body),
        const SizedBox(height: 4),
      ],
      if (answer.conflict != null) _ConflictNote(answer.conflict!),
      if (answer.ownThoughts.isNotEmpty)
        _AiSection.ownThoughts(answer.ownThoughts),
      if (answer.ideas.isNotEmpty) _AiSection.ideas(answer.ideas),
      for (final n in answer.notices)
        // [_ConflictNote] already says it.
        if (n != AnswerTexts.conflict) _Notice(text: n),
      ..._followUp(),
      _Sources(
        answer: answer,
        onOpen: onOpen,
        // Nothing but quotes: they are the answer, so show them.
        expanded: answer.paragraphs.isEmpty && answer.steps.isEmpty,
      ),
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

/// One thing to do, with its number in a circle.
class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text, this.style});

  final int number;
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Text(
                '$number',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: style)),
          ],
        ),
      ),
    );
  }
}

/// The app's question back to the user, with a photo button when it asks
/// for a picture.
class _FollowUp extends StatelessWidget {
  const _FollowUp({required this.text, required this.onAddPhoto});

  final String text;
  final VoidCallback? onAddPhoto;

  static final _asksForPhoto = RegExp('bild|foto', caseSensitive: false);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      key: const ValueKey('follow-up'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AskTexts.fixed(text),
            style: theme.textTheme.bodyLarge?.copyWith(height: 1.45),
          ),
          if (onAddPhoto != null && _asksForPhoto.hasMatch(text)) ...[
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              key: const ValueKey('follow-up-photo'),
              onPressed: onAddPhoto,
              icon: const Icon(Icons.add_a_photo_outlined),
              label: Text(AskTexts.addPhoto),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Källor" with the source names, closed until the user wants to check:
/// the verbatim quotes, any disagreeing passages and every citation.
class _Sources extends StatelessWidget {
  const _Sources({
    required this.answer,
    required this.onOpen,
    required this.expanded,
  });

  final AgentAnswer answer;
  final PassageOpener onOpen;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final passages = answer.sources;
    if (passages.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final names = {for (final p in passages) sourceShortName(p.sourceId)};
    final conflict = answer.conflict;
    return Theme(
      data: theme.copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        key: const ValueKey('answer-sources'),
        initiallyExpanded: expanded,
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(top: 4),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        leading: const Icon(Icons.menu_book_outlined),
        title: Text(
          '${AskTexts.sourcesHeading}: ${names.join(', ')}',
          style: theme.textTheme.titleSmall,
        ),
        children: [
          if (answer.quotes.isNotEmpty) ...[
            Text(AskTexts.quotesHeading, style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            for (final q in answer.quotes)
              _Quote(text: q.text, passage: q.passage, onOpen: onOpen),
          ],
          if (conflict != null) ...[
            Text(AskTexts.conflictHeading, style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            for (final p in [conflict.first, conflict.second])
              _Quote(
                text: PromptBudget.shorten(p.text, 300),
                passage: p,
                onOpen: onOpen,
              ),
          ],
          for (final p in passages)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(passageCitation(p), style: theme.textTheme.bodySmall),
                  const SizedBox(height: 4),
                  _Chips(passages: [p], onOpen: onOpen),
                ],
              ),
            ),
        ],
      ),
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

/// Says that the sources disagree, and on what. Both passages are under
/// "Källor" (guardrail 6).
class _ConflictNote extends StatelessWidget {
  const _ConflictNote(this.conflict);

  final SourceConflict conflict;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.compare_arrows, color: theme.colorScheme.error),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AskTexts.conflictHeading,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  [?conflict.description, AskTexts.conflictNote].join(' '),
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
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
