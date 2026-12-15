import 'passage.dart';

export 'passage.dart';

/// Fixed Swedish texts the app (not the model) writes into answers.
abstract final class AnswerTexts {
  /// Citation rule (README §3): nothing verified.
  static const nothingFound = 'Hittade inget i källorna';

  /// Guardrail 1.
  static const offTopic = 'Det kan jag inte svara på här';

  /// Guardrail 2.
  static const noVerdict =
      'Appen kan inte avgöra om ett skyddsrum är godkänt eller säkert. '
      'Vänd dig till en certifierad skyddsrumssakkunnig för en bedömning.';

  /// Guardrail 3.
  static const structuralReferral =
      'Appen ger inga instruktioner för ändringar i skyddsrummets '
      'konstruktion. Vänd dig till en certifierad skyddsrumssakkunnig.';

  /// Guardrail 5: label before the model's own explanation.
  static const plainLanguageLabel = 'Förklaring i klarspråk:';

  /// Guardrail 6.
  static const conflict =
      'Källorna säger olika eller är otydliga här. Båda avsnitten visas, '
      'och appen väljer inte mellan dem.';

  static String versionStamp(String version) => 'Biblioteksversion $version';
}

enum AnswerStatus { answered, nothingFound, offTopic, refusedStructural }

/// A paragraph (claim) written by the model, with verified citations.
class AnswerParagraph {
  const AnswerParagraph(this.text, this.citations);

  final String text;

  /// Never empty: paragraphs without a verified citation are dropped.
  final List<Passage> citations;
}

/// A verbatim quote from a retrieved passage.
class AnswerQuote {
  const AnswerQuote(this.text, this.passage);

  final String text;
  final Passage passage;
}

/// Two passages that disagree or are unclear (guardrail 6).
class SourceConflict {
  const SourceConflict({
    required this.first,
    required this.second,
    this.description,
  });

  final Passage first;
  final Passage second;

  /// The model's short description, safety-filtered, or null.
  final String? description;
}

/// A verified answer from `Fråga källorna`.
class AgentAnswer {
  const AgentAnswer({
    required this.status,
    this.paragraphs = const [],
    this.quotes = const [],
    this.conflict,
    this.notices = const [],
    this.explanationLabel,
    required this.libraryVersion,
    this.searchesUsed = 0,
    this.searchCap = 0,
    this.droppedClaims = 0,
  });

  final AnswerStatus status;

  /// The model's explanation, each paragraph with verified citations.
  final List<AnswerParagraph> paragraphs;

  /// Verbatim quotes, shown before [paragraphs].
  final List<AnswerQuote> quotes;
  final SourceConflict? conflict;

  /// Fixed app texts (guardrails 2, 3, 6), shown with the answer.
  final List<String> notices;

  /// [AnswerTexts.plainLanguageLabel] when [paragraphs] explain quoted
  /// requirements (guardrail 5); show it before the paragraphs.
  final String? explanationLabel;

  /// Every answer is stamped with it (README §3).
  final String libraryVersion;
  final int searchesUsed;
  final int searchCap;

  /// Claims, quotes or sentences removed by the verifier and guardrails.
  final int droppedClaims;

  /// The cited passages, without duplicates, for "Källor" under the answer.
  List<Passage> get sources {
    final seen = <String>{};
    return [
      for (final p in [
        for (final q in quotes) q.passage,
        for (final para in paragraphs) ...para.citations,
        if (conflict != null) ...[conflict!.first, conflict!.second],
      ])
        if (seen.add(p.chunkId)) p,
    ];
  }

  String get versionStamp => AnswerTexts.versionStamp(libraryVersion);

  /// The whole answer as plain Swedish text (without sources and stamp).
  /// Exactly [AnswerTexts.nothingFound] or [AnswerTexts.offTopic] for
  /// those statuses.
  String get text {
    switch (status) {
      case AnswerStatus.nothingFound:
        return AnswerTexts.nothingFound;
      case AnswerStatus.offTopic:
        return AnswerTexts.offTopic;
      case AnswerStatus.answered || AnswerStatus.refusedStructural:
        return [
          for (final q in quotes) '”${q.text}” (${q.passage.citation})',
          if (paragraphs.isNotEmpty && explanationLabel != null)
            explanationLabel!,
          for (final p in paragraphs) p.text,
          if (conflict != null) ...[
            '”${conflict!.first.text.trim()}” (${conflict!.first.citation})',
            '”${conflict!.second.text.trim()}” (${conflict!.second.citation})',
            if (conflict!.description != null) conflict!.description!,
          ],
          ...notices,
        ].join('\n\n');
    }
  }
}
