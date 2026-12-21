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

  /// Heading over the verified, cited part of an answer.
  static const fromSources = 'Ur källorna';

  /// Heading and caveat over the model's own, uncited thoughts.
  static const ownThoughtsHeading = 'AI:ns egna tankar';
  static const ownThoughtsCaveat =
      'Inte från de officiella källorna. Kontrollera med en '
      'skyddsrumssakkunnig vid behov.';

  /// [ownThoughtsHeading] and [ownThoughtsCaveat] as one line.
  static const ownThoughtsLabel = '$ownThoughtsHeading – inte från de '
      'officiella källorna. Kontrollera med en skyddsrumssakkunnig vid behov.';

  /// Heading and caveat over Idéläge ideas (README §4).
  static const ideasHeading = 'Idéer från AI:n';
  static const ideasCaveat =
      'Nödlösningar och idéer från AI:n – inte från de officiella källorna '
      'och ersätter inte godkänd utrustning.';

  /// Idéläge: after removing combustion ideas, or when asked about it.
  static const combustionWarning =
      'Använd aldrig grill, gasolkök, fotogen, levande ljus, elverk eller '
      'annan förbränning i ett stängt skyddsrum: det ger risk för '
      'kolmonoxidförgiftning och brand.';

  /// Idéläge: after removing other dangerous ideas.
  static const hazardRemoved =
      'Appen föreslår inga kemikalieblandningar, inga ingrepp i '
      'elinstallationer och inga egna åtgärder på skyddsrummets filter, '
      'ventiler, luftintag, ventilation eller gastäta dörr utöver att '
      'kontrollera, rengöra eller byta enligt manualen. Läs i källorna eller '
      'fråga en skyddsrumssakkunnig.';

  /// Idéläge: shown with a cloth stopgap on a leaking door seal.
  static const doorSealStopgap =
      'En provisorisk tätning, till exempel med en fuktad tygbit, återställer '
      'inte skyddsrumsdörrens gastäthet. En skadad packning ska bytas enligt '
      'manualen och aldrig tas bort. Fråga en skyddsrumssakkunnig.';

  /// Heading and caveat over the photo checks: what the AI sees in the
  /// photo, point by point. A description, never a verdict (guardrail 2).
  static const photoChecksHeading = 'Vad fotot visar';
  static const photoChecksCaveat =
      'AI:ns bedömning av fotot, inte en besiktning. Kontrollera själv på '
      'plats.';

  /// The photo check statuses.
  static const looksSo = 'Ser ut så';
  static const looksNot = 'Ser inte ut så';
  static const notVisible = 'Syns inte på fotot';

  static String versionStamp(String version) => 'Biblioteksversion $version';
}

enum AnswerStatus { answered, nothingFound, offTopic, refusedStructural }

/// What a photo shows about one point (`photo_checks`).
enum PhotoCheckStatus {
  /// The photo shows that the point holds ("Ser ut så").
  looksSo('ser_ut_sa', AnswerTexts.looksSo),

  /// The photo shows the opposite ("Ser inte ut så").
  looksNot('ser_inte_ut_sa', AnswerTexts.looksNot),

  /// The photo doesn't show it ("Syns inte på fotot").
  notVisible('syns_inte', AnswerTexts.notVisible);

  const PhotoCheckStatus(this.code, this.svLabel);

  /// As in the answer JSON.
  final String code;

  /// The Swedish label, also in [AgentAnswer.text].
  final String svLabel;

  static PhotoCheckStatus? fromCode(String code) =>
      values.where((s) => s.code == code).firstOrNull;
}

/// One point of a photo assessment: what should hold, with verified
/// citations, and what the photo shows about it.
class PhotoCheck {
  const PhotoCheck({
    required this.point,
    required this.observation,
    required this.status,
    required this.citations,
  });

  /// What the step or the sources say should hold.
  final String point;

  /// What the photo shows. The AI's description, safety-filtered.
  final String observation;
  final PhotoCheckStatus status;

  /// Never empty: a point without a verified citation is dropped.
  final List<Passage> citations;
}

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
    this.ownThoughts = const [],
    this.ideas = const [],
    this.photoChecks = const [],
    required this.libraryVersion,
    this.searchesUsed = 0,
    this.searchCap = 0,
    this.droppedClaims = 0,
  });

  final AnswerStatus status;

  /// With a photo: what it shows, point by point, under
  /// [AnswerTexts.photoChecksHeading]. Shown before the sourced part.
  final List<PhotoCheck> photoChecks;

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

  /// The model's own thoughts, without citations (general knowledge or
  /// reasoning). Safety-filtered like [paragraphs], and always shown apart
  /// from them under [AnswerTexts.ownThoughtsLabel]. Also with
  /// [AnswerStatus.nothingFound], after [AnswerTexts.nothingFound].
  final List<String> ownThoughts;

  /// Idéläge only: improvised solutions and ideas, safety-filtered and
  /// shown apart under [AnswerTexts.ideasHeading].
  final List<String> ideas;

  /// A copy with [extra] notices added.
  AgentAnswer withNotices(List<String> extra) => AgentAnswer(
    status: status,
    paragraphs: paragraphs,
    quotes: quotes,
    conflict: conflict,
    notices: [...notices, ...extra],
    explanationLabel: explanationLabel,
    ownThoughts: ownThoughts,
    ideas: ideas,
    photoChecks: photoChecks,
    libraryVersion: libraryVersion,
    searchesUsed: searchesUsed,
    searchCap: searchCap,
    droppedClaims: droppedClaims,
  );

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
        for (final c in photoChecks) ...c.citations,
        for (final q in quotes) q.passage,
        for (final para in paragraphs) ...para.citations,
        if (conflict != null) ...[conflict!.first, conflict!.second],
      ])
        if (seen.add(p.chunkId)) p,
    ];
  }

  String get versionStamp => AnswerTexts.versionStamp(libraryVersion);

  /// The whole answer as JSON, for the local chat history. Read it back
  /// with [AgentAnswer.fromJson].
  Map<String, Object?> toJson() => {
    'status': status.name,
    'quotes': [
      for (final q in quotes) {'text': q.text, 'passage': _passageToJson(q.passage)},
    ],
    'explanationLabel': explanationLabel,
    'paragraphs': [
      for (final p in paragraphs)
        {
          'text': p.text,
          'citations': [for (final c in p.citations) _passageToJson(c)],
        },
    ],
    'conflict': conflict == null
        ? null
        : {
            'first': _passageToJson(conflict!.first),
            'second': _passageToJson(conflict!.second),
            'description': conflict!.description,
          },
    'notices': notices,
    'ownThoughts': ownThoughts,
    'ideas': ideas,
    'photoChecks': [
      for (final c in photoChecks)
        {
          'point': c.point,
          'observation': c.observation,
          'status': c.status.code,
          'citations': [for (final p in c.citations) _passageToJson(p)],
        },
    ],
    'libraryVersion': libraryVersion,
    'searchesUsed': searchesUsed,
    'searchCap': searchCap,
    'droppedClaims': droppedClaims,
  };

  /// Reads an answer written by [toJson]. Throws [FormatException] when
  /// [json] is not one.
  factory AgentAnswer.fromJson(Map<String, Object?> json) {
    try {
      final conflict = json['conflict'] as Map<String, Object?>?;
      List<Object?> list(String key) => (json[key] as List?) ?? const [];
      return AgentAnswer(
        status: AnswerStatus.values.byName(json['status']! as String),
        quotes: [
          for (final q in list('quotes').cast<Map<String, Object?>>())
            AnswerQuote(
              q['text']! as String,
              _passageFromJson(q['passage']! as Map<String, Object?>),
            ),
        ],
        explanationLabel: json['explanationLabel'] as String?,
        paragraphs: [
          for (final p in list('paragraphs').cast<Map<String, Object?>>())
            AnswerParagraph(p['text']! as String, [
              for (final c in (p['citations']! as List)
                  .cast<Map<String, Object?>>())
                _passageFromJson(c),
            ]),
        ],
        conflict: conflict == null
            ? null
            : SourceConflict(
                first: _passageFromJson(
                  conflict['first']! as Map<String, Object?>,
                ),
                second: _passageFromJson(
                  conflict['second']! as Map<String, Object?>,
                ),
                description: conflict['description'] as String?,
              ),
        notices: list('notices').cast<String>().toList(),
        ownThoughts: list('ownThoughts').cast<String>().toList(),
        ideas: list('ideas').cast<String>().toList(),
        // Absent in answers saved before photo checks existed.
        photoChecks: [
          for (final c in list('photoChecks').cast<Map<String, Object?>>())
            PhotoCheck(
              point: c['point']! as String,
              observation: c['observation']! as String,
              status:
                  PhotoCheckStatus.fromCode(c['status']! as String) ??
                  (throw FormatException('Unknown status: ${c['status']}')),
              citations: [
                for (final p in (c['citations']! as List)
                    .cast<Map<String, Object?>>())
                  _passageFromJson(p),
              ],
            ),
        ],
        libraryVersion: json['libraryVersion']! as String,
        searchesUsed: (json['searchesUsed'] as int?) ?? 0,
        searchCap: (json['searchCap'] as int?) ?? 0,
        droppedClaims: (json['droppedClaims'] as int?) ?? 0,
      );
    } on FormatException {
      rethrow;
    } catch (e) {
      throw FormatException('Not a saved answer: $e');
    }
  }

  /// The whole answer as plain Swedish text (without sources and stamp).
  /// Exactly [AnswerTexts.offTopic] for that status, and exactly
  /// [AnswerTexts.nothingFound] when nothing was found and there are no
  /// own thoughts or ideas.
  String get text {
    final own = [
      if (ownThoughts.isNotEmpty) ...[
        AnswerTexts.ownThoughtsLabel,
        ...ownThoughts,
      ],
      if (ideas.isNotEmpty) ...[
        '${AnswerTexts.ideasHeading}. ${AnswerTexts.ideasCaveat}',
        ...ideas,
      ],
    ];
    switch (status) {
      case AnswerStatus.nothingFound:
        return [AnswerTexts.nothingFound, ...own].join('\n\n');
      case AnswerStatus.offTopic:
        return AnswerTexts.offTopic;
      case AnswerStatus.answered || AnswerStatus.refusedStructural:
        return [
          if (photoChecks.isNotEmpty) ...[
            '${AnswerTexts.photoChecksHeading}. '
                '${AnswerTexts.photoChecksCaveat}',
            for (final c in photoChecks)
              '${c.point} (${c.citations.first.citation}): '
                  '${c.status.svLabel}. ${c.observation}',
          ],
          for (final q in quotes) '”${q.text}” (${q.passage.citation})',
          if (paragraphs.isNotEmpty && explanationLabel != null)
            explanationLabel!,
          for (final p in paragraphs) p.text,
          if (conflict != null) ...[
            '”${conflict!.first.text.trim()}” (${conflict!.first.citation})',
            '”${conflict!.second.text.trim()}” (${conflict!.second.citation})',
            if (conflict!.description != null) conflict!.description!,
          ],
          ...own,
          ...notices,
        ].join('\n\n');
    }
  }
}

Map<String, Object?> _passageToJson(Passage p) => {
  'chunkId': p.chunkId,
  'sectionId': p.sectionId,
  'sectionTitle': p.sectionTitle,
  'sectionNumber': p.sectionNumber,
  'sourceId': p.sourceId,
  'sourceTitle': p.sourceTitle,
  'page': p.page,
  'pageIndex': p.pageIndex,
  'text': p.text,
  'libraryVersion': p.libraryVersion,
};

Passage _passageFromJson(Map<String, Object?> j) => Passage(
  chunkId: j['chunkId']! as String,
  sectionId: j['sectionId']! as String,
  sectionTitle: j['sectionTitle']! as String,
  sectionNumber: j['sectionNumber'] as String?,
  sourceId: j['sourceId']! as String,
  sourceTitle: j['sourceTitle']! as String,
  page: j['page']! as String,
  pageIndex: j['pageIndex']! as int,
  text: j['text']! as String,
  libraryVersion: j['libraryVersion']! as String,
);
