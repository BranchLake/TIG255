import 'dart:io';

import 'package:flutter/foundation.dart';

import '../ai/analyzer.dart';
import '../diagnostics/diag_log.dart';
import '../retrieval/retriever.dart';
import 'answer_schema.dart';
import 'citation_verifier.dart';
import 'clarify.dart';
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

  /// Upper limit on tool rounds per thinking level. Null: the search cap
  /// plus [extraRounds] (Gemini). Gemma passes [onDeviceMaxRounds].
  final int Function(ThinkingLevel level)? maxRounds;

  /// The engine's context window in tokens, read on every ask. Null (or a
  /// null result): no limit, prompts are not trimmed (Gemini).
  final int? Function()? contextTokens;

  /// Offline caps (README §3): Snabb 2 rounds, Grundlig 10.
  static int onDeviceMaxRounds(ThinkingLevel level) =>
      level == ThinkingLevel.snabb ? 2 : 10;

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
  @override
  Future<AgentAnswer> ask(AskRequest request) async {
    final ctx = contextTokens?.call();
    final trace = _Trace();
    final setup =
        '${engine.runtimeType}, läge ${request.mode.name}, '
        'nivå ${request.thinkingLevel.name}, '
        'idéläge ${request.ideaMode ? 'på' : 'av'}, '
        'kontext ${ctx ?? 'obegränsad'}, bilder ${request.photos.length}, '
        'historik ${request.history.length}';
    try {
      final answer = await _ask(request, ctx, trace);
      trace.end();
      DiagLog.instance.info(
        'AI',
        'Fråga klar: $setup; ${trace.summary}; status ${answer.status.name}',
      );
      return answer;
    } on AiException catch (e) {
      trace.end();
      DiagLog.instance.error(
        'AI',
        'Fråga misslyckades i ${trace.phase}: $setup; ${trace.summary}; '
            'fel ${e.kind.name}${e.code == null ? '' : ' kod ${e.code}'}'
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

  Future<AgentAnswer> _ask(AskRequest request, int? ctx, _Trace trace) async {
    final ask = Clarify.questionFor(request);
    if (ask != null &&
        !Guardrails.asksStructural(request.question) &&
        !Guardrails.asksForVerdict(request.question)) {
      return AgentAnswer(
        status: AnswerStatus.needsInfo,
        followUp: ask,
        libraryVersion: libraryVersion,
      );
    }
    final cap = searchCap(request.thinkingLevel, request.mode);
    final ledger = RetrievalLedger(photos: request.photos);
    final system = AgentPrompts.toolPhase(
      searchCap: cap,
      ideaMode: request.ideaMode,
    );
    final specs = [for (final t in tools) t.spec];
    final budget = ctx == null ? null : PromptBudget(ctx);
    final toolRoom = budget?.available(
      system: system,
      extraTokens: PromptBudget.specsTokens(specs),
    );
    // Small context: keep only the newest history that leaves room for
    // the searches (the answer phase fits its own history).
    final toolRequest = toolRoom == null
        ? request
        : PromptBudget.trimHistory(
            request,
            toolRoom - _minToolRoom - _searchRoom,
          );
    final conversation = EngineConversation(
      system: system,
      messages: [
        UserMessage(
          AgentPrompts.userMessage(toolRequest),
          photos: request.photos,
        ),
      ],
    );
    final byName = {for (final t in tools) t.spec.name: t};

    var searches = 0;
    var draft = '';
    final limit = maxRounds?.call(request.thinkingLevel) ?? cap + extraRounds;
    for (var round = 0; round < limit; round++) {
      // Out of room: stop searching and answer with what we have.
      if (toolRoom != null &&
          toolRoom - PromptBudget.conversationTokens(conversation) <
              _minToolRoom) {
        break;
      }
      trace.rounds++;
      final reply = await engine.toolTurn(
        conversation,
        tools: specs,
        thinking: request.thinkingLevel,
      );
      conversation.messages.add(reply);
      draft = reply.text;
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
          // Share what is left (minus room for the next reply) between
          // this round's results.
          final left =
              toolRoom -
              PromptBudget.conversationTokens(conversation) -
              _replyReserve;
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
      // Cap reached: no more tool turns, go straight to the answer.
      if (searches >= cap) break;
    }

    // The model answered without looking anything up. Search for it: with
    // a reply to the app's own question, for the question it was about.
    final mayAsk = !AgentPrompts.hasAsked(request);
    if (searches == 0 && ledger.isEmpty) {
      final original = request.history
          .where((t) => t.role == ChatRole.user)
          .lastOrNull
          ?.text;
      searches++;
      await byName['search_library']!.run({
        'query': mayAsk || original == null
            ? request.question
            : '$original ${request.question}',
      }, ledger);
    }

    trace
      ..searches = searches
      ..startAnswer();
    // Small context: only passages that fit are shown, and only those can
    // be cited.
    var answerLedger = ledger;
    var answerText = AgentPrompts.answerMessage(
      request,
      ledger.passages,
      draft,
    );
    if (budget != null) {
      final fit = budget.fitAnswer(request, ledger.passages, draft);
      answerLedger = fit.ledger;
      answerText = fit.message;
    }
    final answerConversation = EngineConversation(
      system: AgentPrompts.answerSystem(
        ideaMode: request.ideaMode,
        onDevice: budget != null,
        mayAsk: mayAsk,
      ),
      messages: [UserMessage(answerText, photos: request.photos)],
    );
    final parsed = await _answerJson(
      answerConversation,
      request.thinkingLevel,
      answerSchema(
        ideaMode: request.ideaMode,
        onDevice: budget != null,
        mayAsk: mayAsk,
      ),
      mayAsk: mayAsk,
    );
    return finalize(
      budget == null ? parsed : parsed.withCleanCuts(),
      answerLedger,
      question: request.question,
      searchesUsed: searches,
      searchCap: cap,
      ideaMode: request.ideaMode,
    );
  }

  /// The structured call, retried once if the JSON is unusable.
  Future<DraftAnswer> _answerJson(
    EngineConversation conversation,
    ThinkingLevel thinking,
    Map<String, Object?> schema, {
    required bool mayAsk,
  }) async {
    Object? lastError;
    for (var attempt = 0; attempt < 2; attempt++) {
      final json = await engine.jsonTurn(
        conversation,
        schema: schema,
        thinking: thinking,
      );
      try {
        final draft = DraftAnswer.parse(json);
        // Not every service enforces the schema's list of statuses.
        if (!mayAsk && draft.status == 'needs_info' && attempt == 0) continue;
        return draft;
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
      List<AnswerParagraph> steps = const [],
      String? followUp,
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
        steps: steps,
        followUp: followUp,
        quotes: quotes,
        conflict: conflict,
        notices: notices,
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

    // Guardrails 2 and 3 on the model's own words, cited or not.
    String filter(String text) {
      final (kept, verdicts) = Guardrails.removeSentences(
        text,
        Guardrails.verdict.hasMatch,
      );
      if (verdicts > 0) verdictRemoved = true;
      final (rest, structural) = Guardrails.removeSentences(
        kept,
        Guardrails.isStructuralInstruction,
      );
      if (structural > 0) structuralRemoved = true;
      dropped += verdicts + structural;
      return rest.trim();
    }

    // Hazards (README §4): only in the model's uncited words.
    var combustionRemoved = false;
    var hazardRemoved = false;
    var sealStopgap = false;
    String filterUncited(String text) {
      // Source text pasted without a citation says nothing in the AI's own
      // words; it only fills the screen.
      if (Guardrails.copiesSource(text, ledger.passages)) {
        dropped++;
        return '';
      }
      final (kept, fire) = Guardrails.removeSentences(
        filter(text),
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
    final steps = <AnswerParagraph>[];
    final own = <String>[];
    // On filters, valves, doors and the like an invented action is a
    // danger, so there the words must be traceable to the source.
    final sensitive =
        Guardrails.touchesProtection(question) ||
        [...draft.paragraphs, ...draft.steps].any(
          (p) =>
              Guardrails.touchesProtection(p.text) ||
              Guardrails.protectionUse(p.text) != ProtectionUse.none,
        );
    var stepsRemoved = false;

    void addClaim(DraftParagraph p, List<AnswerParagraph> to) {
      final citations = verifier.verify(p.citations);
      if (citations.isEmpty) {
        // Invented citations are removed; the text is the AI's own.
        if (p.citations.any((c) => c.trim().isNotEmpty)) dropped++;
        final text = filterUncited(p.text);
        if (text.isNotEmpty) own.add(text);
        return;
      }
      // The words the model says it builds on must be in the source.
      final basis = p.sourceText;
      final found = basis == null ? null : verifier.basis(basis, citations);
      final isStep = identical(to, steps);
      if (found == null && (isStep || (basis != null && sensitive))) {
        dropped++;
        if (isStep) stepsRemoved = true;
        return;
      }
      if (found != null &&
          !citations.any((c) => c.chunkId == found.chunkId)) {
        citations.add(found);
      }
      var text = filter(p.text);
      if (sensitive) {
        final (kept, invented) = Guardrails.removeSentences(
          text,
          (s) => Guardrails.inventsAction(s, citations),
        );
        if (invented > 0) {
          dropped += invented;
          stepsRemoved = true;
          text = kept;
        }
      }
      cited.addAll(citations);
      if (text.isEmpty) return;
      to.add(AnswerParagraph(text, citations));
    }

    for (final p in draft.paragraphs) {
      addClaim(p, paragraphs);
    }
    for (final s in draft.steps) {
      // The app numbers the steps itself.
      final text = s.text.replaceFirst(RegExp(r'^\s*\d+[.)]\s+'), '');
      addClaim(s.withText(text), steps);
    }
    // A procedure with holes in it is worse than none.
    if (stepsRemoved) steps.clear();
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
      if (a != null &&
          b != null &&
          a.chunkId != b.chunkId &&
          (c.description ?? '').trim().isNotEmpty) {
        // Without a word on what differs, the passages are usually just
        // about different things.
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
      dropped +=
          paragraphs.length + steps.length + own.length + ideas.length;
      paragraphs.clear();
      steps.clear();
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
    if (verdictRemoved || Guardrails.asksForVerdict(question)) {
      notices.add(AnswerTexts.noVerdict);
    }
    if (combustionRemoved || Guardrails.combustion.hasMatch(question)) {
      notices.add(AnswerTexts.combustionWarning);
    }
    if (hazardRemoved) notices.add(AnswerTexts.hazardRemoved);
    if (stepsRemoved && sensitive && !structural) {
      notices.add(AnswerTexts.stepsNotInSources);
    }
    if (sensitive && steps.isNotEmpty) notices.add(AnswerTexts.compareSteps);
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

    // The question back to the user. It has no source, so it may only ask.
    final (asked, _) = Guardrails.removeSentences(
      draft.followUp,
      (s) => !Guardrails.isSafeQuestion(s),
    );
    final followUp = asked.isEmpty ? null : asked;
    final claims = [...paragraphs, ...steps];
    if (claims.isEmpty &&
        conflict == null &&
        ideas.isEmpty &&
        (draft.status == 'needs_info' ||
            (draft.status == 'answered' && followUp != null))) {
      return make(
        AnswerStatus.needsInfo,
        followUp: followUp ?? AnswerTexts.askForModel,
        notices: notices,
        dropped: dropped + own.length,
      );
    }

    // Guardrail 5: verbatim quote plus a marked plain-language explanation.
    // Own thoughts may add to the quote, never replace it.
    String? label;
    final protection =
        Guardrails.touchesProtection(question) ||
        claims.any((p) => Guardrails.touchesProtection(p.text)) ||
        own.any(Guardrails.touchesProtection) ||
        ideas.any(Guardrails.touchesProtection);
    if (protection && claims.isNotEmpty) {
      if (quotes.isEmpty) {
        final p = claims
            .expand((p) => p.citations)
            .firstWhere(
              (p) => Guardrails.touchesProtection(p.text),
              orElse: () => claims.first.citations.first,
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
    if (claims.isEmpty && quotes.isEmpty && conflict == null) {
      return make(
        AnswerStatus.nothingFound,
        followUp: followUp,
        ownThoughts: own,
        ideas: ideas,
        notices: own.isEmpty && ideas.isEmpty
            ? [
                for (final n in notices)
                  if (n == AnswerTexts.combustionWarning ||
                      n == AnswerTexts.stepsNotInSources)
                    n,
              ]
            : notices,
        dropped: dropped,
      );
    }

    return make(
      AnswerStatus.answered,
      paragraphs: paragraphs,
      steps: steps,
      followUp: followUp,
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
      for (final p in [...draft.paragraphs, ...draft.steps])
        for (final c in p.citations)
          if (ledger.resolve(c).isEmpty) c,
    };
    debugPrint(
      'AgentAnalyzer: model status ${draft.status}, '
      '${draft.paragraphs.length} paragraphs, ${draft.steps.length} steps, '
      '${draft.ownThoughts.length} own thoughts, ${draft.ideas.length} ideas, '
      '${draft.quotes.length} quotes; ledger ${ledger.passages.length} '
      'passages; result ${a.status.name}, ${a.paragraphs.length} cited, '
      '${a.ownThoughts.length} own, ${a.droppedClaims} dropped'
      '${unresolved.isEmpty ? '' : '; unresolved ids: ${unresolved.take(5).join(', ')}'}',
    );
  }
}

/// Timings of one question, for [DiagLog].
class _Trace {
  final _clock = Stopwatch()..start();
  int? _toolMs;
  int? _answerMs;
  int rounds = 0;
  int searches = 0;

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
      'sökfas ${_toolMs ?? 0} ms ($rounds rundor, $searches sökningar), '
      'svarsfas ${_answerMs == null ? '-' : '$_answerMs ms'}';
}
