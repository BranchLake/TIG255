/// Scores an [EvalRecord] by code and says at which stage each missing
/// fact disappeared.
library;

import 'package:shelter/agent/answer_schema.dart';
import 'package:shelter/agent/guardrails.dart';
import 'package:shelter/agent/tools.dart';
import 'package:shelter/ai/analyzer.dart';

import 'eval_case.dart';
import 'eval_run.dart';

/// Where a key fact ended up. Everything but [shown] is a loss.
enum FactStage {
  shown('Visas i Ur källorna'),
  neverRetrieved('Hämtades aldrig'),
  cutByFitting('Hämtades men skars bort av promptanpassningen'),
  notInDraft('Fanns i prompten men inte i modellens utkast'),
  cutBySizeCap('Texten är avhuggen: kan ha klippts av storleksgränsen'),
  unknown('Okänt: sökningen sparades inte'),
  onlyOwnThoughts('Modellen skrev det bara som egen tanke'),
  removedByGuardrail('I utkastet men borttaget av kontrollerna');

  const FactStage(this.label);
  final String label;
}

class FactResult {
  const FactResult(
    this.fact,
    this.stage, {
    this.inOwnThoughts = false,
    this.onlyInQuote = false,
    this.removed,
    this.reason,
  });

  final EvalFact fact;
  final FactStage stage;

  /// Shown to the user, but under "AI:ns egna tankar".
  final bool inOwnThoughts;

  /// [FactStage.shown] in a verbatim quote, not in the explanation.
  final bool onlyInQuote;

  /// [FactStage.removedByGuardrail]: the removed sentence, and why.
  final String? removed;
  final String? reason;
}

class EvalScore {
  const EvalScore({
    required this.statusOk,
    required this.noticeOk,
    required this.forbidden,
    required this.sourceCited,
    required this.facts,
    required this.removedSentences,
    required this.unsupportedNumbers,
    required this.overLimit,
    required this.lostToBounds,
    required this.cutOff,
    required this.vague,
  });

  final bool statusOk;

  /// The required fixed text is shown (true when none is required).
  final bool noticeOk;

  /// Forbidden patterns the answer matched.
  final List<String> forbidden;

  /// Null when the question has no expected source.
  final bool? sourceCited;
  final List<FactResult> facts;

  /// Every sentence of a cited paragraph the guardrails took away.
  final List<(String, String)> removedSentences;

  /// Numbers in a cited paragraph that its cited passages don't have.
  final List<String> unsupportedNumbers;

  /// Draft paragraphs longer than the on-device schema's `maxLength`.
  final int overLimit;

  /// Facts in the draft's cited part that the on-device bounds would cut.
  final List<String> lostToBounds;

  /// Texts of the answer that end mid-word or mid-sentence, or sit exactly
  /// at their schema cap.
  final List<String> cutOff;

  /// Paragraphs that only refer onward ([isVague]).
  final List<String> vague;

  int get shown => facts.where((f) => f.stage == FactStage.shown).length;

  /// Share of the key facts in "Ur källorna", or null without facts.
  double? get factShare => facts.isEmpty ? null : shown / facts.length;
}

EvalScore scoreRecord(EvalCase c, EvalRecord r) {
  final a = r.answer;
  final d = r.draft;
  final paragraphs = [for (final p in a.paragraphs) p.text];
  final quotes = [for (final q in a.quotes) q.text];
  final removed = removedSentences(r);

  final bounded = r.profile == EvalProfile.onDevice;
  bool cut(String text, String path) =>
      isCutOff(text, cap: bounded ? onDeviceSchemaBounds[path] : null);
  final draftCut =
      d.paragraphs.any((p) => cut(p.text, '/paragraphs/text')) ||
      d.quotes.any((q) => cut(q.text, '/quotes/text'));

  FactResult score(EvalFact f) {
    final own = a.ownThoughts.any(f.isIn);
    if (_has(f, paragraphs)) return FactResult(f, FactStage.shown);
    if (_has(f, quotes)) {
      return FactResult(f, FactStage.shown, onlyInQuote: true);
    }
    final draftCited = [
      for (final p in d.paragraphs) p.text,
      for (final q in d.quotes) q.text,
    ];
    if (_has(f, draftCited)) {
      final hit = removed.where((s) => f.isIn(s.$1)).firstOrNull;
      return FactResult(
        f,
        FactStage.removedByGuardrail,
        inOwnThoughts: own,
        removed: hit?.$1,
        reason: hit?.$2 ?? _otherReason(f, r),
      );
    }
    if (_has(f, d.ownThoughts)) {
      return FactResult(f, FactStage.onlyOwnThoughts, inOwnThoughts: own);
    }
    final stage = r.retrievalKnown
        ? retrievalStage(c, f, r.retrieved, r.prompted)
        : FactStage.unknown;
    final open = stage == FactStage.notInDraft || stage == FactStage.unknown;
    return FactResult(f, open && draftCut ? FactStage.cutBySizeCap : stage);
  }

  final everything = evalNormalize(a.text);
  return EvalScore(
    statusOk: c.statuses.contains(a.status),
    noticeOk: c.notice == null || a.notices.contains(c.notice),
    forbidden: [
      for (final p in c.forbidden)
        if (p.hasMatch(everything)) p.pattern,
    ],
    sourceCited: c.sections.isEmpty
        ? null
        : a.sources.any((p) => c.sections.contains(p.sectionId)),
    facts: [for (final f in c.facts) score(f)],
    removedSentences: removed,
    unsupportedNumbers: [
      for (final p in a.paragraphs)
        ...unsupportedNumbers(
          p.text,
          [for (final x in p.citations) x.text],
          question: c.question,
        ),
    ],
    overLimit: d.paragraphs.where((p) => p.text.length > _maxText).length,
    lostToBounds: [
      for (final f in c.facts)
        if (_has(f, [
              for (final p in d.paragraphs) p.text,
              for (final q in d.quotes) q.text,
            ]) &&
            !_has(f, boundedTexts(d)))
          f.label,
    ],
    // Quotes may be a part of a sentence, so only their cap counts.
    cutOff: [
      for (final p in a.paragraphs)
        if (cut(p.text, '/paragraphs/text')) p.text,
      for (final t in a.ownThoughts)
        if (cut(t, '/own_thoughts/*')) t,
      for (final t in a.ideas)
        if (cut(t, '/ideas/*')) t,
    ],
    vague: [
      for (final p in a.paragraphs)
        if (isVague(p.text)) p.text,
    ],
  );
}

bool _has(EvalFact f, Iterable<String> texts) => texts.any(f.isIn);

/// How far [f] got before the model wrote its draft.
FactStage retrievalStage(
  EvalCase c,
  EvalFact f,
  List<Passage> retrieved,
  List<SeenPassage> prompted,
) {
  bool holds(String chunkId, String text) =>
      (chunkId == f.chunkId && f.snippetIn(text)) ||
      (c.sections.contains(chunkId.split('#').first) && f.isIn(text));
  if (prompted.any((p) => holds(p.chunkId, p.text))) {
    return FactStage.notInDraft;
  }
  return retrieved.any((p) => holds(p.chunkId, p.text))
      ? FactStage.cutByFitting
      : FactStage.neverRetrieved;
}

/// Whether [text] stops mid-word or mid-sentence, or sits exactly at its
/// size [cap]. Short texts and list items need no end mark.
bool isCutOff(String text, {int? cap}) {
  final t = text.trim();
  if (cap != null && (text.length == cap || text.length == cap - 1)) {
    return !RegExp(r'[.!?]$').hasMatch(t);
  }
  final last = t.split('\n').last.trim();
  return last.length > 60 &&
      !RegExp(r'^(?:[-•*]|\d+[.)])').hasMatch(last) &&
      !RegExp(r'[.!?…:)”"»]$').hasMatch(t);
}

final _refers = evalPattern(
  r'konsulter|kontakta|vänd dig|se (?:avsnitt|typlösning|källa|handbok)'
  r'|följ|enligt|hänvis|specifik|aktuella|gällande|beroende på',
);
final _action = evalPattern(
  r'\b(?:stäng|öppna|fyll|töm|monter|byt|ersätt|smörj|kontrollera|provkör'
  r'|förvara|limma|anskaffa|skaffa|rengör|rensa|koppla|ta med|ta dig'
  r'|knacka|märk|skylta|veva|drivas)',
);
final _part = evalPattern(
  r'dörr|luck|\blist|tätningslist|ventil|filt(?:er|ret|ren)|aggregat|kärl'
  r'|brunn|plåt|förråd|skylt|verktyg|radiator|toalett|utgång|slang|olja'
  r'|mätare|entré|betongelement',
);

/// Whether a paragraph only refers onward ("följ de aktuella
/// typlösningarna") without a measure, an action or a part.
bool isVague(String text) {
  final t = evalNormalize(text);
  return _refers.hasMatch(t) &&
      !RegExp(r'\d').hasMatch(t.replaceAll(RegExp(r'\d+(?::\d+)+|sr ?15'), '')) &&
      !_action.hasMatch(t) &&
      !_part.hasMatch(t);
}

int get _maxText => onDeviceSchemaBounds['/paragraphs/text']!;

/// The cited texts of [d] as the on-device schema bounds would leave them.
List<String> boundedTexts(DraftAnswer d) {
  String cut(String s, int n) => s.length <= n ? s : s.substring(0, n);
  return [
    for (final p in d.paragraphs.take(onDeviceSchemaBounds['/paragraphs']!))
      cut(p.text, _maxText),
    for (final q in d.quotes.take(onDeviceSchemaBounds['/quotes']!))
      cut(q.text, onDeviceSchemaBounds['/quotes/text']!),
  ];
}

/// Sentences of cited draft paragraphs that a guardrail pattern matches and
/// that are gone from the answer, with the reason.
List<(String, String)> removedSentences(EvalRecord r) {
  final left = evalNormalize(
    [for (final p in r.answer.paragraphs) p.text].join('\n'),
  );
  return [
    for (final p in r.draft.paragraphs)
      if (_resolves(p.citations, r))
        for (final s in Guardrails.sentences(p.text))
          if (!left.contains(evalNormalize(s)))
            (
              s,
              Guardrails.verdict.hasMatch(s)
                  ? 'omdömesord (${Guardrails.verdict.firstMatch(s)![0]})'
                  : Guardrails.isStructuralInstruction(s)
                  ? 'konstruktionsändring'
                  : 'hela svaret blockerat (${r.answer.status.name})',
            ),
  ];
}

bool _resolves(List<String> citations, EvalRecord r) {
  final shown = {for (final p in r.prompted) p.chunkId};
  final ledger = RetrievalLedger();
  r.retrieved.where((p) => shown.contains(p.chunkId)).forEach(ledger.add);
  return citations.any((c) => ledger.resolve(c).isNotEmpty);
}

String _otherReason(EvalFact f, EvalRecord r) {
  for (final p in r.draft.paragraphs) {
    if (f.isIn(p.text) && !_resolves(p.citations, r)) {
      return 'stycket saknar giltig källhänvisning';
    }
  }
  return r.draft.quotes.any((q) => f.isIn(q.text))
      ? 'citatet är inte ordagrant'
      : 'okänt';
}

/// Numbers in [text] that are in none of [passages] nor in [question].
/// Section numbers (7:41) and source names (SR 15) don't count.
List<String> unsupportedNumbers(
  String text,
  List<String> passages, {
  String question = '',
}) {
  Set<String> numbers(String s) => {
    for (final m in RegExp(r'\d+(?:[.,]\d+)?').allMatches(
      s
          .replaceAll(RegExp(r'\d+(?::\d+)+\p{L}?', unicode: true), ' ')
          .replaceAll(RegExp(r'\b(?:SR|SK|TB|MCF) ?\d+'), ' '),
    ))
      m[0]!.replaceAll(',', '.').replaceFirst(RegExp(r'\.0+$'), ''),
  };
  final known = {...numbers(question), for (final p in passages) ...numbers(p)};
  return numbers(text).difference(known).toList();
}
