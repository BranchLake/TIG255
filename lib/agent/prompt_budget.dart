import 'dart:convert';
import 'dart:math' as math;

import '../ai/analyzer.dart';
import 'answer_schema.dart';
import 'prompts.dart';
import 'tools.dart';

/// Keeps prompts inside a small context window (on-device Gemma, 4 096
/// tokens). Engines with a huge window (Gemini) pass no budget and nothing
/// here runs.
class PromptBudget {
  const PromptBudget(
    this.contextTokens, {
    this.outputTokens = 1024,
    this.contentScale = 1.0,
  });

  /// The engine's whole context window, input and output together.
  final int contextTokens;

  /// Reserved for the model's reply.
  final int outputTokens;

  /// Share of the room left for content (question, history, passages,
  /// search results) that is used. Below 1 when the model reported a full
  /// context although the estimate fit (context compaction): the fixed
  /// parts (reply, system prompt, schema) stay, the content shrinks.
  final double contentScale;

  /// Conservative: Swedish text, JSON and chunk ids (digits are single
  /// tokens) tokenize at about 3 chars/token; 2,5 leaves a real margin.
  static int estimate(String s) => (s.length / 2.5).ceil();

  /// Chat-template tokens around each message (role markers, tool-call
  /// framing).
  static const messageOverhead = 12;

  /// Tokens one photo takes in the on-device model's context.
  static const photoTokens = 300;

  /// Tokens left for the conversation after the reply, the system prompt
  /// and [extraTokens] (schema or tool specs) are reserved.
  int available({required String system, int extraTokens = 0}) =>
      ((contextTokens -
                  outputTokens -
                  estimate(system) -
                  extraTokens -
                  math.max(_slack, contextTokens ~/ 20)) *
              contentScale)
          .floor();

  /// Always left free, or 5 % of a larger window: [estimate] is only an
  /// estimate.
  static const _slack = 150;

  static int specsTokens(List<ToolSpec> specs) => estimate(
    jsonEncode([
      for (final s in specs)
        {'n': s.name, 'd': s.description, 'p': s.parameters},
    ]),
  );

  static int schemaTokens(Map<String, Object?> schema) =>
      estimate(jsonEncode(schema));

  static int messageTokens(EngineMessage m) => switch (m) {
    UserMessage() =>
      estimate(m.text) + photoTokens * m.photos.length + messageOverhead,
    ModelMessage() =>
      estimate(m.text) +
          estimate(jsonEncode([for (final c in m.toolCalls) c.args])) +
          8 * m.toolCalls.length +
          messageOverhead,
    ToolResultsMessage() =>
      estimate(jsonEncode([for (final r in m.results) r.response])) +
          messageOverhead * m.results.length,
  };

  static int conversationTokens(EngineConversation c) =>
      c.messages.fold(0, (n, m) => n + messageTokens(m));

  /// Cuts [text] to [maxChars], at a word end, and marks the cut.
  static String shorten(String text, int maxChars) {
    final t = text.trim();
    if (t.length <= maxChars) return t;
    var cut = t.substring(0, maxChars);
    final space = cut.lastIndexOf(RegExp(r'\s'));
    if (space > maxChars * 0.6) cut = cut.substring(0, space);
    return '${cut.trimRight()} …';
  }

  /// The shortest a passage is cut to, in characters. Less says too little,
  /// so it is left out instead.
  static const minPassageChars = 250;

  /// Room kept for a second passage when the first one must be cut, so the
  /// model can still see two sources that disagree.
  static const secondPassageTokens = 240;

  /// When not everything fits, this many of the best passages stay whole
  /// and the ones after them get at most [lowerPassageChars], so one long
  /// passage in the middle doesn't push out the next.
  static const wholePassages = 2;
  static const lowerPassageChars = 700;

  /// Which of the [count] passages (best first) to show in [tokens], and in
  /// how many characters each (null: whole). All of them whole if they fit.
  /// Else the best [wholePassages] stay whole, the ones after them are
  /// shortened, and the ones that then don't fit are left out.
  ///
  /// [cost] is the tokens of passage `i` cut to `chars`, or whole.
  static List<(int, int?)> _fitRanked(
    int count,
    int tokens,
    int Function(int i, int? chars) cost,
  ) {
    final all = [for (var i = 0; i < count; i++) cost(i, null)];
    if (all.fold(0, (n, c) => n + c) <= tokens) {
      return [for (var i = 0; i < count; i++) (i, null)];
    }
    final fit = <(int, int?)>[];
    var left = tokens;
    for (var i = 0; i < count; i++) {
      final most = i < wholePassages ? null : lowerPassageChars;
      final wanted = cost(i, most);
      if (wanted <= left) {
        fit.add((i, most));
        left -= wanted;
        continue;
      }
      final room =
          i == 0 && count > 1 && left >= 2 * secondPassageTokens
          ? left - math.min(cost(1, null), secondPassageTokens)
          : left;
      var chars = (room * 2.5).floor();
      while (chars >= minPassageChars && cost(i, chars) > room) {
        chars -= 20;
      }
      if (chars < minPassageChars) continue;
      fit.add((i, chars));
      left -= cost(i, chars);
    }
    return fit;
  }

  /// Shrinks a tool response (`passages` list of maps with `text`, best
  /// first) to at most [tokens]: the best passages stay whole, the lowest
  /// ranked are shortened or dropped. The best one is always there.
  ///
  /// [evenly]: every passage matters as much (the sources of a guide step),
  /// so all are shortened alike before any is dropped.
  static Map<String, Object?> fitToolResponse(
    Map<String, Object?> response,
    int tokens, {
    bool evenly = false,
  }) {
    final raw = response['passages'];
    if (raw is! List || raw.isEmpty) return response;
    if (estimate(jsonEncode(response)) <= tokens) return response;
    var passages = [for (final p in raw) Map<String, Object?>.from(p as Map)];
    Map<String, Object?> build(
      List<Map<String, Object?>> ps, {
      bool cut = false,
    }) => {
      ...response,
      'passages': ps,
      if (cut) 'note': 'Fler träffar uteslöts för att rymmas.',
    };
    if (!evenly) {
      Map<String, Object?> cutTo(int i, int? chars) => chars == null
          ? passages[i]
          : {
              ...passages[i],
              'text': shorten('${passages[i]['text']}', chars),
            };
      final fit = _fitRanked(
        passages.length,
        tokens - estimate(jsonEncode(build(const [], cut: true))),
        (i, chars) => estimate(jsonEncode(cutTo(i, chars))) + 1,
      );
      if (fit.isEmpty) fit.add((0, minPassageChars));
      return build([
        for (final (i, chars) in fit) cutTo(i, chars),
      ], cut: fit.length < passages.length);
    }
    for (final cap in const [900, 600, 400, 250]) {
      passages = [
        for (final p in passages) {...p, 'text': shorten('${p['text']}', cap)},
      ];
      if (estimate(jsonEncode(build(passages))) <= tokens) {
        return build(passages);
      }
    }
    while (passages.length > 1 &&
        estimate(jsonEncode(build(passages, cut: true))) > tokens) {
      passages = passages.sublist(0, passages.length - 1);
    }
    return build(passages, cut: true);
  }

  /// The answer-phase message and the ledger of the passages it actually
  /// contains, from [passages] with the best first. Only those may be cited.
  AnswerFit fitAnswer(AskRequest r, List<Passage> passages, String draft) {
    final room = available(
      system: AgentPrompts.answerSystem(ideaMode: r.ideaMode, onDevice: true),
      extraTokens: schemaTokens(
        answerSchema(ideaMode: r.ideaMode, onDevice: true),
      ),
    );
    final question = AgentPrompts.userMessage(_withoutHistory(r));
    // A small window keeps less of the tool phase's summary: the passages
    // themselves are worth more.
    final draftText = shorten(draft, contextTokens <= 4096 ? 300 : 1200);
    final fixed =
        estimate(question) +
        photoTokens * r.photos.length +
        estimate(draftText) +
        messageOverhead +
        120;
    var left = room - fixed;

    // Passages first, in rank order; history only gets what is left.
    final (shown, texts) = fitPassages(passages, left);
    for (var i = 0; i < shown.length; i++) {
      left -= _passageTokens(shown[i], texts[i]);
    }

    // Newest history that fits, dropping the oldest first. A turn too long
    // for what is left goes in shortened before it is dropped.
    final history = <ChatTurn>[];
    final all = r.history.length > 6
        ? r.history.sublist(r.history.length - 6)
        : r.history;
    for (final t in all.reversed) {
      var turn = t;
      var cost = estimate(turn.text) + 8;
      if (cost > left) {
        turn = ChatTurn(t.role, shorten(t.text, historyTurnChars.last));
        cost = estimate(turn.text) + 8;
        if (cost > left) break;
      }
      left -= cost;
      history.insert(0, turn);
    }

    final message = AgentPrompts.answerMessage(
      _withHistory(r, history),
      shown,
      draftText,
      passageTexts: texts,
    );
    final ledger = RetrievalLedger();
    shown.forEach(ledger.add);
    return AnswerFit(message, ledger);
  }

  /// The [passages] (in rank order) that fit in [tokens] as
  /// `[chunkId] citation\ntext` blocks, with their texts. The best stay
  /// whole; the lowest ranked are shortened or dropped.
  static (List<Passage>, List<String>) fitPassages(
    List<Passage> passages,
    int tokens,
  ) {
    if (tokens <= 0) return (const [], const []);
    String text(int i, int? chars) =>
        chars == null ? passages[i].text : shorten(passages[i].text, chars);
    final fit = _fitRanked(
      passages.length,
      tokens,
      (i, chars) => _passageTokens(passages[i], text(i, chars)),
    );
    return (
      [for (final (i, _) in fit) passages[i]],
      [for (final (i, chars) in fit) text(i, chars)],
    );
  }

  static int _passageTokens(Passage p, String text) =>
      estimate('[${p.chunkId}] ${p.citation}\n$text') + 4;

  /// How short history turns get, step by step, before old turns are
  /// dropped.
  static const historyTurnChars = [600, 300];

  /// [r] with its history compacted until its user message (and photos)
  /// fits in [maxTokens]: first every turn shortened ([historyTurnChars]),
  /// then the oldest turns dropped. The question itself always stays.
  static AskRequest trimHistory(AskRequest r, int maxTokens) {
    int cost(AskRequest q) => messageTokens(
      UserMessage(AgentPrompts.userMessage(q), photos: q.photos),
    );
    var history = r.history.length > 6
        ? r.history.sublist(r.history.length - 6)
        : r.history;
    var trimmed = _withHistory(r, history);
    for (final chars in historyTurnChars) {
      if (history.isEmpty || cost(trimmed) <= maxTokens) return trimmed;
      history = shortenTurns(history, chars);
      trimmed = _withHistory(r, history);
    }
    while (history.isNotEmpty && cost(trimmed) > maxTokens) {
      history = history.sublist(1);
      trimmed = _withHistory(r, history);
    }
    return trimmed;
  }

  /// Every turn of [history] cut to at most [maxChars].
  static List<ChatTurn> shortenTurns(List<ChatTurn> history, int maxChars) => [
    for (final t in history) ChatTurn(t.role, shorten(t.text, maxChars)),
  ];

  /// Tokens an older search result is shrunk to by [compactToolResults].
  static const compactResultTokens = 200;

  /// Shrinks the tool results in [c] older than the newest [keepLast]
  /// to [compactResultTokens] each (short passages, the lowest ranked
  /// dropped). The model keeps their ids and citations; the full texts
  /// stay in the retrieval ledger, which is what the answer phase uses.
  /// Returns the tokens saved.
  static int compactToolResults(EngineConversation c, {int keepLast = 1}) {
    final before = conversationTokens(c);
    var kept = 0;
    for (var i = c.messages.length - 1; i >= 0; i--) {
      final m = c.messages[i];
      if (m is! ToolResultsMessage) continue;
      if (kept++ < keepLast) continue;
      c.messages[i] = ToolResultsMessage([
        for (final r in m.results)
          ToolResult(
            callId: r.callId,
            name: r.name,
            response: fitToolResponse(r.response, compactResultTokens),
          ),
      ]);
    }
    return before - conversationTokens(c);
  }

  static AskRequest _withoutHistory(AskRequest r) => _withHistory(r, const []);

  static AskRequest _withHistory(AskRequest r, List<ChatTurn> h) => AskRequest(
    question: r.question,
    photos: r.photos,
    history: h,
    thinkingLevel: r.thinkingLevel,
    mode: r.mode,
    ideaMode: r.ideaMode,
  );
}

class AnswerFit {
  const AnswerFit(this.message, this.ledger);
  final String message;
  final RetrievalLedger ledger;
}
