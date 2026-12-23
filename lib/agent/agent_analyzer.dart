import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../ai/analyzer.dart';
import '../diagnostics/diag_log.dart';
import '../retrieval/retriever.dart';
import 'answer_schema.dart';
import 'citation_verifier.dart';
import 'cut_text.dart';
import 'guardrails.dart';
import 'prompt_budget.dart';
import 'prompts.dart';
import 'tools.dart';

/// [Analyzer] on top of any [ChatEngine] (README §3, §4, §8).
///
/// 1. Tool phase: the model calls `search_library` / `get_section` (and
///    any [extraTools]) until it stops or the search cap is reached.
/// 2. Answer phase: a separate structured call returns [answerJsonSchema]
///    JSON, given the question and every retrieved passage.
/// 3. The citation verifier and the guardrails turn that draft into an
///    [AgentAnswer] stamped with [libraryVersion].
class AgentAnalyzer implements Analyzer {
  AgentAnalyzer({
    required this.engine,
    required Retriever retriever,
    required SectionSource sections,
    required this.libraryVersion,
    List<AgentTool> extraTools = const [],
    this.maxRounds,
    this.contextTokens,
  }) : tools = [
         SearchLibraryTool(retriever, sections),
         GetSectionTool(sections),
         ...extraTools,
       ];

  final ChatEngine engine;
  final String libraryVersion;
  final List<AgentTool> tools;

  /// Firm limit on tool rounds per thinking level, `get_section` rounds
  /// included. Null: the search cap plus [extraRounds] (Gemini). Gemma passes [onDeviceMaxRounds].
  final int Function(ThinkingLevel level)? maxRounds;

  /// The engine's context window in tokens, read on every ask. Null (or a
  /// null result): no limit, prompts are not trimmed (Gemini).
  final int? Function()? contextTokens;

  /// Offline: one round per allowed search (README §3), plus one
  /// `get_section` round in Snabb and three in Grundlig, so reading a
  /// section never costs a search.
  static int onDeviceMaxRounds(ThinkingLevel level) =>
      level == ThinkingLevel.snabb ? 3 : 13;

  static const _minToolRoom = 500;
  static const _replyReserve = 200;

  /// Room kept free in the tool phase for at least one search result.
  static const _searchRoom = 700;

  /// Tool rounds allowed beyond the search cap (for `get_section`).
  static const extraRounds = 3;

  @override
  Future<EngineAvailability> availability() => engine.availability();

  /// Logs one line per question to [DiagLog]: the setup, the time per
  /// phase and the outcome. Never the question or the answer text.
  /// Context compaction: the share of the content room (what is left after
  /// the reply, system prompt and schema) the prompts are fitted to, per
  /// level. When the model still reports a full context (the token count
  /// is an estimate), the prompt is fitted again one level smaller instead
  /// of failing.
  static const compactionScales = [1.0, 0.7, 0.45];

  /// Questions in a row without an overflow before the start level is
  /// relaxed by one.
  static const relaxAfter = 3;

  /// The compaction level the next question starts at: raised after an
  /// overflow, so the next question doesn't overflow first.
  int get startLevel => _startLevel;
  int _startLevel = 0;
  int? _levelFor;
  int _calm = 0;

  void _learn(_Compaction c) {
    if (c.overflows > 0) {
      _calm = 0;
      _startLevel = math
          .max(c.level, _startLevel + 1)
          .clamp(0, compactionScales.length - 1);
    } else if (++_calm >= relaxAfter && _startLevel > 0) {
      _calm = 0;
      _startLevel--;
    }
  }

  @override
  Future<AgentAnswer> ask(AskRequest request) async {
    final ctx = contextTokens?.call();
    // A new AI-minne size: what was learned no longer applies.
    if (ctx != _levelFor) {
      _levelFor = ctx;
      _startLevel = 0;
      _calm = 0;
    }
    final trace = _Trace();
    final compaction = _Compaction(_startLevel);
    final setup =
        '${engine.runtimeType}, läge ${request.mode.name}, '
        'nivå ${request.thinkingLevel.name}, '
        'idéläge ${request.ideaMode ? 'på' : 'av'}, '
        'kontext ${ctx ?? 'obegränsad'}, bilder ${request.photos.length}, '
        'historik ${request.history.length}'
        '${ctx == null ? '' : ', komprimering ${compaction.level}'}';
    try {
      final answer = await _ask(request, ctx, trace, compaction);
      if (ctx != null) _learn(compaction);
      trace.end();
      DiagLog.instance.info(
        'AI',
        'Fråga klar: $setup; ${trace.summary}; '
            '${compaction.describe}status ${answer.status.name}',
      );
      return answer;
    } on AiException catch (e) {
      if (ctx != null) _learn(compaction);
      trace.end();
      DiagLog.instance.error(
        'AI',
        'Fråga misslyckades i ${trace.phase}: $setup; ${trace.summary}; '
            '${compaction.describe}fel ${e.kind.name}${e.code == null ? '' : ' kod ${e.code}'}'
            '${e.cause == null ? '' : ', orsak ${e.cause.runtimeType}'}',
      );
      rethrow;
    } catch (e) {
      trace.end();
      DiagLog.instance.error(
        'AI',
        'Fråga misslyckades i ${trace.phase}: $setup; ${trace.summary}; '
            'oväntat fel ${e.runtimeType}',
      );
      rethrow;
    }
  }

  Future<AgentAnswer> _ask(
    AskRequest request,
    int? ctx,
    _Trace trace,
    _Compaction compaction,
  ) async {
    final cap = searchCap(request.thinkingLevel, request.mode);
    final ledger = RetrievalLedger(photos: request.photos);
    final system = AgentPrompts.toolPhase(
      searchCap: cap,
      ideaMode: request.ideaMode,
      onDevice: ctx != null,
    );
    final specs = [for (final t in tools) t.spec];
    // Small context: prompts are fitted to the window at the current
    // compaction level. Null: no limit (Gemini).
    PromptBudget? budget() => ctx == null
        ? null
        : PromptBudget(ctx, contentScale: compactionScales[compaction.level]);
    int? toolRoomNow() => budget()?.available(
      system: system,
      extraTokens: PromptBudget.specsTokens(specs),
    );
    // Keep only the (shortened) history that leaves room for the searches;
    // the answer phase fits its own history.
    EngineConversation startConversation(int? room) {
      final toolRequest = room == null
          ? request
          : PromptBudget.trimHistory(
              request,
              room - _minToolRoom - _searchRoom,
            );
      return EngineConversation(
        system: system,
        messages: [
          UserMessage(
            AgentPrompts.userMessage(toolRequest),
            photos: request.photos,
          ),
        ],
      );
    }

    var toolRoom = toolRoomNow();
    var conversation = startConversation(toolRoom);
    final byName = {for (final t in tools) t.spec.name: t};

    var searches = 0;
    var draft = '';
    final limit = maxRounds?.call(request.thinkingLevel) ?? cap + extraRounds;
    var round = 0;
    var searchDirectly = false;
    // After the last search the model gets one more turn, to read a section.
    var lastTurn = false;
    while (round < limit) {
      if (toolRoom != null &&
          toolRoom - PromptBudget.conversationTokens(conversation) <
              _minToolRoom + _searchRoom) {
        // Getting full: shrink the older search results (their full texts
        // stay in the ledger for the answer phase).
        final saved = PromptBudget.compactToolResults(conversation);
        if (saved > 0) {
          trace.compactions++;
          _log('sökfasen: äldre sökresultat komprimerade, ca $saved token');
        }
      }
      // Out of room: stop searching and answer with what we have (or, with
      // nothing yet, with a search on the question itself).
      if (toolRoom != null &&
          toolRoom - PromptBudget.conversationTokens(conversation) <
              _minToolRoom) {
        searchDirectly = ledger.passages.isEmpty;
        break;
      }
      trace.rounds++;
      final ModelMessage reply;
      try {
        reply = await engine.toolTurn(
          conversation,
          tools: specs,
          thinking: request.thinkingLevel,
        );
      } on AiException catch (e) {
        if (e.kind != AiErrorKind.contextFull || ctx == null) {
          // The extra turn is optional: answer with what was found.
          if (lastTurn && ledger.passages.isNotEmpty) break;
          rethrow;
        }
        compaction.overflows++;
        if (ledger.passages.isNotEmpty) {
          // Sources found already: answer with them.
          _log('sökfasen: kontexten full, svarar med det som hittats');
          break;
        }
        if (compaction.canRaise) {
          compaction.level++;
          _log(
            'sökfasen: kontexten full, försöker igen på nivå '
            '${compaction.level}',
          );
          toolRoom = toolRoomNow();
          conversation = startConversation(toolRoom);
          continue;
        }
        // Nothing fits, even at the smallest level.
        searchDirectly = true;
        break;
      }
      round++;
      conversation.messages.add(reply);
      if (reply.text.trim().isNotEmpty) draft = reply.text;
      if (reply.toolCalls.isEmpty) break;

      final results = <ToolResult>[];
      for (final call in reply.toolCalls) {
        final tool = byName[call.name];
        Map<String, Object?> response;
        if (tool == null) {
          response = {'error': 'Okänt verktyg: ${call.name}'};
        } else if (tool.countsAsSearch && searches >= cap) {
          response = {'error': AgentPrompts.capReached};
        } else {
          if (tool.countsAsSearch) searches++;
          response = await tool.run(call.args, ledger);
          if (tool.countsAsSearch) {
            response = {...response, 'searchesLeft': cap - searches};
          }
        }
        if (toolRoom != null) {
          // Share what is left (minus room for the next reply and for one
          // more turn) between this round's results. The full texts are in
          // the ledger for the answer phase.
          int leftNow() =>
              toolRoom! -
              PromptBudget.conversationTokens(conversation) -
              _replyReserve -
              _minToolRoom;
          var left = leftNow();
          if (left < _searchRoom) {
            final saved = PromptBudget.compactToolResults(
              conversation,
              keepLast: 0,
            );
            if (saved > 0) {
              trace.compactions++;
              _log('sökfasen: äldre sökresultat komprimerade, ca $saved token');
              left = leftNow();
            }
          }
          response = PromptBudget.fitToolResponse(
            response,
            (left ~/ reply.toolCalls.length).clamp(100, 1 << 30),
          );
        }
        results.add(
          ToolResult(callId: call.id, name: call.name, response: response),
        );
      }
      conversation.messages.add(ToolResultsMessage(results));
      // Cap reached: one more turn, for get_section, then the answer.
      if (lastTurn) break;
      lastTurn = searches >= cap;
    }

    // The model couldn't search within the context, or didn't: search the
    // question itself so the answer phase still has sources. Whether the
    // question is about shelters at all is still the model's to say.
    if ((searchDirectly || searches == 0) &&
        request.question.trim().isNotEmpty) {
      final search = byName[SearchLibraryTool.name];
      if (search != null) {
        DiagLog.instance.info(
          'AI',
          'Sökfasen: modellen sökte inte, söker på frågan direkt',
        );
        await search.run({'query': request.question}, ledger);
        searches++;
      }
    }

    trace
      ..searches = searches
      ..startAnswer();
    // Small context: only passages that fit are shown, and only those can
    // be cited. A full context fits them again one compaction level
    // smaller (fewer and shorter passages, less history).
    while (true) {
      final fitter = budget();
      var answerLedger = ledger;
      var answerText = AgentPrompts.answerMessage(
        request,
        ledger.passages,
        draft,
      );
      if (fitter != null) {
        final fit = fitter.fitAnswer(request, ledger.ranked, draft);
        answerLedger = fit.ledger;
        answerText = fit.message;
      }
      final answerConversation = EngineConversation(
        system: AgentPrompts.answerSystem(
          ideaMode: request.ideaMode,
          onDevice: fitter != null,
        ),
        messages: [UserMessage(answerText, photos: request.photos)],
      );
      final DraftAnswer parsed;
      try {
        parsed = await _answerJson(
          answerConversation,
          request.thinkingLevel,
          answerSchema(ideaMode: request.ideaMode, onDevice: fitter != null),
        );
      } on AiException catch (e) {
        if (e.kind != AiErrorKind.contextFull ||
            fitter == null ||
            !compaction.canRaise) {
          rethrow;
        }
        compaction.overflows++;
        compaction.level++;
        _log(
          'svarsfasen: kontexten full, försöker igen på nivå '
          '${compaction.level}',
        );
        continue;
      }
      return finalize(
        fitter == null ? parsed : parsed.withoutCutTexts(),
        answerLedger,
        question: request.question,
        searchesUsed: searches,
        searchCap: cap,
        ideaMode: request.ideaMode,
      );
    }
  }

  static void _log(String line) =>
      DiagLog.instance.info('AI', 'Komprimering, $line');

  /// The structured call, retried once if the JSON is unusable.
  Future<DraftAnswer> _answerJson(
    EngineConversation conversation,
    ThinkingLevel thinking,
    Map<String, Object?> schema,
  ) async {
    Object? lastError;
    for (var attempt = 0; attempt < 2; attempt++) {
      final json = await engine.jsonTurn(
        conversation,
        schema: schema,
        thinking: thinking,
      );
      try {
        return DraftAnswer.parse(json);
      } on FormatException catch (e) {
        lastError = e;
      }
    }
    throw AiException(AiErrorKind.badResponse, cause: lastError);
  }

  /// Verifies [draft] against [ledger] and applies guardrails 1–6.
  ///
  /// Paragraphs with a verified citation are the answer "Ur källorna".
  /// Paragraphs without one (also when every citation was invented, and
  /// the invented ids are removed) and `own_thoughts` become
  /// [AgentAnswer.ownThoughts], shown apart and marked as not from the
  /// sources. Verified content always wins over the model's status label:
  /// a `nothing_found` with cited paragraphs is still an answer.
  ///
  /// With [ideaMode] (Idéläge), `ideas` become [AgentAnswer.ideas]; without
  /// it they are ignored. Own thoughts and ideas also lose sentences about
  /// combustion and other hazards ([Guardrails.isHazard]).
  AgentAnswer finalize(
    DraftAnswer draft,
    RetrievalLedger ledger, {
    required String question,
    int searchesUsed = 0,
    int searchCap = 0,
    bool ideaMode = false,
  }) {
    AgentAnswer make(
      AnswerStatus status, {
      List<AnswerParagraph> paragraphs = const [],
      List<AnswerQuote> quotes = const [],
      SourceConflict? conflict,
      List<String> notices = const [],
      String? explanationLabel,
      List<String> ownThoughts = const [],
      List<String> ideas = const [],
      int dropped = 0,
    }) {
      final answer = AgentAnswer(
        status: status,
        paragraphs: paragraphs,
        quotes: quotes,
        conflict: conflict,
        notices: [
          // An emergency: first, whatever the answer is.
          if (Guardrails.asksGasLeak(question)) AnswerTexts.gasLeak,
          ...notices,
        ],
        explanationLabel: explanationLabel,
        ownThoughts: ownThoughts,
        ideas: ideas,
        libraryVersion: libraryVersion,
        searchesUsed: searchesUsed,
        searchCap: searchCap,
        droppedClaims: dropped,
      );
      _trace(draft, ledger, answer);
      return answer;
    }

    // Guardrail 1.
    if (draft.status == 'off_topic') return make(AnswerStatus.offTopic);

    final verifier = CitationVerifier(ledger);
    var dropped = 0;
    var verdictRemoved = false;
    var structuralRemoved = false;
    final cited = <Passage>[];

    // Guardrail 2: to "är vårt skyddsrum säkert?" a "ja" is a verdict.
    final asksOwnSafety = Guardrails.asksOwnSafety(question);

    // Guardrails 2 and 3 on the model's own words, cited or not.
    String filter(String text, {bool trimmed = false}) {
      // The mark of a trimmed text is not one of its sentences.
      final marked = trimmed && text.endsWith(CutText.mark);
      final (kept, verdicts) = Guardrails.removeSentences(
        marked ? text.substring(0, text.length - CutText.mark.length) : text,
        Guardrails.verdict.hasMatch,
      );
      if (verdicts > 0) verdictRemoved = true;
      final (rest, structural) = Guardrails.removeSentences(
        kept,
        Guardrails.isStructuralInstruction,
      );
      if (structural > 0) structuralRemoved = true;
      dropped += verdicts + structural;
      var left = rest.trim();
      if (asksOwnSafety) {
        final answer = Guardrails.withoutBareVerdict(left);
        if (answer.length < left.length) verdictRemoved = true;
        left = answer;
      }
      return marked && left.isNotEmpty ? '$left${CutText.mark}' : left;
    }

    // Hazards (README §4): only in the model's uncited words.
    var combustionRemoved = false;
    var hazardRemoved = false;
    var sealStopgap = false;
    String filterUncited(String text) {
      final (kept, fire) = Guardrails.removeSentences(
        filter(Guardrails.stripAiLabel(text)),
        Guardrails.combustion.hasMatch,
      );
      if (fire > 0) combustionRemoved = true;
      final (rest, hazards) = Guardrails.removeSentences(
        kept,
        Guardrails.isHazard,
      );
      if (hazards > 0) hazardRemoved = true;
      dropped += fire + hazards;
      if (Guardrails.sentences(
        rest,
      ).any((x) => Guardrails.protectionUse(x) == ProtectionUse.sealStopgap)) {
        sealStopgap = true;
      }
      return rest.trim();
    }

    final paragraphs = <AnswerParagraph>[];
    final own = <String>[];
    for (final p in draft.paragraphs) {
      final citations = verifier.verify(p.citations);
      if (citations.isEmpty) {
        // Invented citations are removed; the text is the AI's own.
        if (p.citations.any((c) => c.trim().isNotEmpty)) dropped++;
        if (p.unfinished) continue;
        final text = filterUncited(p.text);
        if (text.isNotEmpty) own.add(text);
        continue;
      }
      final text = filter(p.text, trimmed: p.unfinished);
      cited.addAll(citations);
      if (text.isEmpty) continue;
      paragraphs.add(AnswerParagraph(text, citations));
    }
    for (final t in draft.ownThoughts) {
      final text = filterUncited(t);
      if (text.isNotEmpty) own.add(text);
    }
    final ideas = <String>[
      if (ideaMode)
        for (final t in draft.ideas)
          if (filterUncited(t) case final text when text.isNotEmpty) text,
    ];

    final quotes = <AnswerQuote>[];
    final quoted = <String>{};
    for (final q in draft.quotes) {
      final verified = verifier.verifyQuote(q);
      if (verified == null) {
        dropped++;
      } else if (quoted.add(verified.text)) {
        quotes.add(verified);
      }
    }

    SourceConflict? conflict;
    final c = draft.conflict;
    if (c != null) {
      final a = verifier.single(c.firstChunkId);
      final b = verifier.single(c.secondChunkId);
      // A model that can't say what differs has most likely seen a
      // conflict that isn't there (small models flag overlapping or
      // complementary passages), so a conflict needs a description.
      final described = c.description?.trim().isNotEmpty ?? false;
      if (a != null && b != null && a.chunkId != b.chunkId && described) {
        final description = c.description == null
            ? ''
            : Guardrails.removeSentences(
                c.description!,
                (s) =>
                    Guardrails.verdict.hasMatch(s) ||
                    Guardrails.isStructuralInstruction(s),
              ).$1.trim();
        conflict = SourceConflict(
          first: a,
          second: b,
          description: description.isEmpty ? null : description,
        );
      } else {
        dropped++;
      }
    }

    final notices = <String>[];
    if (conflict != null) notices.add(AnswerTexts.conflict);

    // Guardrail 3: structural questions get quotes and a referral only,
    // no explanation and no own thoughts.
    final structural =
        draft.status == 'refused_structural' ||
        Guardrails.asksStructural(question);
    if (structural) {
      dropped += paragraphs.length + own.length + ideas.length;
      paragraphs.clear();
      own.clear();
      ideas.clear();
      if (quotes.isEmpty) {
        final basis = cited.isNotEmpty ? cited : ledger.passages;
        for (final p in basis.take(2)) {
          quotes.add(AnswerQuote(CitationVerifier.normalize(p.text), p));
        }
      }
    }
    if (structural || structuralRemoved) {
      notices.add(AnswerTexts.structuralReferral);
    }

    // Guardrail 2.
    if (verdictRemoved ||
        asksOwnSafety ||
        Guardrails.asksForVerdict(question)) {
      notices.add(AnswerTexts.noVerdict);
    }
    if (combustionRemoved || Guardrails.combustion.hasMatch(question)) {
      notices.add(AnswerTexts.combustionWarning);
    }
    if (hazardRemoved) notices.add(AnswerTexts.hazardRemoved);
    if (sealStopgap) notices.add(AnswerTexts.doorSealStopgap);

    if (structural) {
      return make(
        AnswerStatus.refusedStructural,
        quotes: quotes,
        conflict: conflict,
        notices: notices,
        dropped: dropped,
      );
    }

    // Guardrail 5: verbatim quote plus a marked plain-language explanation.
    // Own thoughts may add to the quote, never replace it.
    String? label;
    final protection =
        Guardrails.touchesProtection(question) ||
        paragraphs.any((p) => Guardrails.touchesProtection(p.text)) ||
        own.any(Guardrails.touchesProtection) ||
        ideas.any(Guardrails.touchesProtection);
    if (protection && paragraphs.isNotEmpty) {
      if (quotes.isEmpty) {
        final p = paragraphs
            .expand((p) => p.citations)
            .firstWhere(
              (p) => Guardrails.touchesProtection(p.text),
              orElse: () => paragraphs.first.citations.first,
            );
        quotes.add(AnswerQuote(Guardrails.protectionQuote(p), p));
      }
      label = AnswerTexts.plainLanguageLabel;
    }
    // Idéläge: the verbatim quote still comes first, from any retrieved
    // passage on the topic.
    if (protection && quotes.isEmpty && conflict == null && ideas.isNotEmpty) {
      final basis = [...cited, ...ledger.passages];
      for (final p in basis) {
        if (Guardrails.touchesProtection(p.text)) {
          quotes.add(AnswerQuote(Guardrails.protectionQuote(p), p));
          break;
        }
      }
    }
    if (protection && quotes.isEmpty && conflict == null) {
      dropped += own.length;
      own.clear();
    }

    // Citation rule: nothing verified. Own thoughts may follow the fixed
    // text, never replace it.
    if (paragraphs.isEmpty && quotes.isEmpty && conflict == null) {
      return make(
        AnswerStatus.nothingFound,
        ownThoughts: own,
        ideas: ideas,
        notices: own.isEmpty && ideas.isEmpty
            ? [
                for (final n in notices)
                  if (n == AnswerTexts.combustionWarning ||
                      asksOwnSafety && n == AnswerTexts.noVerdict)
                    n,
              ]
            : notices,
        dropped: dropped,
      );
    }

    return make(
      AnswerStatus.answered,
      paragraphs: paragraphs,
      quotes: quotes,
      conflict: conflict,
      notices: notices,
      explanationLabel: label,
      ownThoughts: own,
      ideas: ideas,
      dropped: dropped,
    );
  }

  /// On in debug builds, off in release builds and under `flutter test`.
  static bool debugTrace =
      kDebugMode && !Platform.environment.containsKey('FLUTTER_TEST');

  /// Debug builds only: how the draft fared, so a run of "Hittade inget i
  /// källorna" can be explained. Counts and ids only, never user text.
  static void _trace(DraftAnswer draft, RetrievalLedger ledger, AgentAnswer a) {
    if (!debugTrace) return;
    final unresolved = {
      for (final p in draft.paragraphs)
        for (final c in p.citations)
          if (ledger.resolve(c).isEmpty) c,
    };
    debugPrint(
      'AgentAnalyzer: model status ${draft.status}, '
      '${draft.paragraphs.length} paragraphs, '
      '${draft.ownThoughts.length} own thoughts, ${draft.ideas.length} ideas, '
      '${draft.quotes.length} quotes; ledger ${ledger.passages.length} '
      'passages; result ${a.status.name}, ${a.paragraphs.length} cited, '
      '${a.ownThoughts.length} own, ${a.droppedClaims} dropped'
      '${unresolved.isEmpty ? '' : '; unresolved ids: ${unresolved.take(5).join(', ')}'}',
    );
  }
}

/// The compaction level of one question and how often the model reported
/// a full context.
class _Compaction {
  _Compaction(this.level);

  /// Index into [AgentAnalyzer.compactionScales].
  int level;
  int overflows = 0;

  bool get canRaise => level < AgentAnalyzer.compactionScales.length - 1;

  /// For the log line; empty when nothing overflowed.
  String get describe => overflows == 0
      ? ''
      : 'kontexten full $overflows gånger, slutnivå $level; ';
}

/// Timings of one question, for [DiagLog].
class _Trace {
  final _clock = Stopwatch()..start();
  int? _toolMs;
  int? _answerMs;
  int rounds = 0;
  int searches = 0;
  int compactions = 0;

  bool _answering = false;

  String get phase => _answering ? 'svarsfasen' : 'sökfasen';

  void startAnswer() {
    _answering = true;
    _toolMs = _clock.elapsedMilliseconds;
  }

  void end() {
    final total = _clock.elapsedMilliseconds;
    if (_answering) {
      _answerMs = total - _toolMs!;
    } else {
      _toolMs = total;
    }
    _clock.stop();
  }

  String get summary =>
      'sökfas ${_toolMs ?? 0} ms ($rounds rundor, $searches sökningar'
      '${compactions == 0 ? '' : ', $compactions komprimeringar'}), '
      'svarsfas ${_answerMs == null ? '-' : '$_answerMs ms'}';
}
