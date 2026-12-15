import '../ai/analyzer.dart';
import '../retrieval/retriever.dart';
import 'answer_schema.dart';
import 'citation_verifier.dart';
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

  /// Tool rounds allowed beyond the search cap (for `get_section`).
  static const extraRounds = 3;

  @override
  Future<EngineAvailability> availability() => engine.availability();

  @override
  Future<AgentAnswer> ask(AskRequest request) async {
    final cap = searchCap(request.thinkingLevel, request.mode);
    final ledger = RetrievalLedger(photos: request.photos);
    final conversation = EngineConversation(
      system: AgentPrompts.toolPhase(searchCap: cap),
      messages: [
        UserMessage(AgentPrompts.userMessage(request), photos: request.photos),
      ],
    );
    final specs = [for (final t in tools) t.spec];
    final ctx = contextTokens?.call();
    final budget = ctx == null ? null : PromptBudget(ctx);
    final toolRoom = budget?.available(
      system: conversation.system,
      extraTokens: PromptBudget.specsTokens(specs),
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
      system: AgentPrompts.answerPhase,
      messages: [UserMessage(answerText, photos: request.photos)],
    );
    final parsed = await _answerJson(answerConversation, request.thinkingLevel);
    return finalize(
      parsed,
      answerLedger,
      question: request.question,
      searchesUsed: searches,
      searchCap: cap,
    );
  }

  /// The structured call, retried once if the JSON is unusable.
  Future<DraftAnswer> _answerJson(
    EngineConversation conversation,
    ThinkingLevel thinking,
  ) async {
    Object? lastError;
    for (var attempt = 0; attempt < 2; attempt++) {
      final json = await engine.jsonTurn(
        conversation,
        schema: answerJsonSchema,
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
  AgentAnswer finalize(
    DraftAnswer draft,
    RetrievalLedger ledger, {
    required String question,
    int searchesUsed = 0,
    int searchCap = 0,
  }) {
    AgentAnswer make(
      AnswerStatus status, {
      List<AnswerParagraph> paragraphs = const [],
      List<AnswerQuote> quotes = const [],
      SourceConflict? conflict,
      List<String> notices = const [],
      String? explanationLabel,
      int dropped = 0,
    }) => AgentAnswer(
      status: status,
      paragraphs: paragraphs,
      quotes: quotes,
      conflict: conflict,
      notices: notices,
      explanationLabel: explanationLabel,
      libraryVersion: libraryVersion,
      searchesUsed: searchesUsed,
      searchCap: searchCap,
      droppedClaims: dropped,
    );

    // Guardrail 1.
    if (draft.status == 'off_topic') return make(AnswerStatus.offTopic);

    final verifier = CitationVerifier(ledger);
    var dropped = 0;
    var verdictRemoved = false;
    var structuralRemoved = false;
    final cited = <Passage>[];

    final paragraphs = <AnswerParagraph>[];
    for (final p in draft.paragraphs) {
      final citations = verifier.verify(p.citations);
      if (citations.isEmpty) {
        dropped++;
        continue;
      }
      cited.addAll(citations);
      var (text, removed) = Guardrails.removeSentences(
        p.text,
        Guardrails.verdict.hasMatch,
      );
      if (removed > 0) verdictRemoved = true;
      dropped += removed;
      final (rest, structural) = Guardrails.removeSentences(
        text,
        Guardrails.isStructuralInstruction,
      );
      if (structural > 0) structuralRemoved = true;
      dropped += structural;
      text = rest.trim();
      if (text.isEmpty) continue;
      paragraphs.add(AnswerParagraph(text, citations));
    }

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
      if (a != null && b != null && a.chunkId != b.chunkId) {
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

    // Guardrail 3: structural questions get quotes and a referral only.
    final structural =
        draft.status == 'refused_structural' ||
        Guardrails.asksStructural(question);
    if (structural) {
      dropped += paragraphs.length;
      paragraphs.clear();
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

    if (structural) {
      return make(
        AnswerStatus.refusedStructural,
        quotes: quotes,
        conflict: conflict,
        notices: notices,
        dropped: dropped,
      );
    }

    // Citation rule: nothing verified left.
    if (draft.status == 'nothing_found' ||
        (paragraphs.isEmpty && quotes.isEmpty && conflict == null)) {
      return make(AnswerStatus.nothingFound, dropped: dropped);
    }

    // Guardrail 5: verbatim quote plus a marked plain-language explanation.
    String? label;
    final protection =
        Guardrails.touchesProtection(question) ||
        paragraphs.any((p) => Guardrails.touchesProtection(p.text));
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

    return make(
      AnswerStatus.answered,
      paragraphs: paragraphs,
      quotes: quotes,
      conflict: conflict,
      notices: notices,
      explanationLabel: label,
      dropped: dropped,
    );
  }
}
