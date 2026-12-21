import 'dart:convert';

import '../ai/analyzer.dart';
import 'answer_schema.dart';
import 'prompts.dart';
import 'tools.dart';

/// Keeps prompts inside a small context window (on-device Gemma, 4 096
/// tokens). Engines with a huge window (Gemini) pass no budget and nothing
/// here runs.
class PromptBudget {
  const PromptBudget(this.contextTokens, {this.outputTokens = 1024});

  /// The engine's whole context window, input and output together.
  final int contextTokens;

  /// Reserved for the model's reply.
  final int outputTokens;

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
      contextTokens - outputTokens - estimate(system) - extraTokens - _slack;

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

  /// Shrinks a tool response (`passages` list of maps with `text`) to at
  /// most [tokens]: shortens long passages, then drops the lowest ranked.
  static Map<String, Object?> fitToolResponse(
    Map<String, Object?> response,
    int tokens,
  ) {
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
  /// contains. Only those may be cited.
  AnswerFit fitAnswer(AskRequest r, List<Passage> passages, String draft) {
    final room = available(
      system: AgentPrompts.answerSystem(
        ideaMode: r.ideaMode,
        onDevice: true,
        mayAsk: !AgentPrompts.hasAsked(r),
      ),
      extraTokens: schemaTokens(
        answerSchema(ideaMode: r.ideaMode, onDevice: true),
      ),
    );
    final question = AgentPrompts.userMessage(_withoutHistory(r));
    // A small window keeps less of the tool phase's summary.
    final draftText = shorten(draft, contextTokens <= 4096 ? 600 : 1200);
    final fixed =
        estimate(question) +
        (r.history.isEmpty ? 0 : estimate(AgentPrompts.askedBefore)) +
        photoTokens * r.photos.length +
        estimate(draftText) +
        messageOverhead +
        120;
    var left = room - fixed;

    // Passages first, in rank order; history only gets what is left.
    var shown = <Passage>[];
    var texts = <String>[];
    if (left > 0) {
      for (final cap in const [100000, 1200, 800, 500, 300]) {
        final cut = [for (final p in passages) shorten(p.text, cap)];
        var used = 0;
        final fit = <int>[];
        for (var i = 0; i < passages.length; i++) {
          final cost = _passageTokens(passages[i], cut[i]);
          if (used + cost > left) break;
          used += cost;
          fit.add(i);
        }
        if (fit.length == passages.length || cap == 300) {
          shown = [for (final i in fit) passages[i]];
          texts = [for (final i in fit) cut[i]];
          break;
        }
      }
    }
    for (var i = 0; i < shown.length; i++) {
      left -= _passageTokens(shown[i], texts[i]);
    }

    // Newest history that fits, dropping the oldest first.
    final history = <ChatTurn>[];
    final all = r.history.length > 6
        ? r.history.sublist(r.history.length - 6)
        : r.history;
    for (final t in all.reversed) {
      final cost = estimate(t.text) + 8;
      if (cost > left) break;
      left -= cost;
      history.insert(0, t);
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

  static int _passageTokens(Passage p, String text) =>
      estimate('[${p.chunkId}] ${p.citation}\n$text') + 4;

  /// [r] with only the newest history turns that keep its user message
  /// (and photos) within [maxTokens]. The question itself always stays.
  static AskRequest trimHistory(AskRequest r, int maxTokens) {
    int cost(AskRequest q) => messageTokens(
      UserMessage(AgentPrompts.userMessage(q), photos: q.photos),
    );
    var history = r.history.length > 6
        ? r.history.sublist(r.history.length - 6)
        : r.history;
    var trimmed = _withHistory(r, history);
    while (history.isNotEmpty && cost(trimmed) > maxTokens) {
      history = history.sublist(1);
      trimmed = _withHistory(r, history);
    }
    return trimmed;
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
