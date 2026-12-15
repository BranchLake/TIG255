import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/agent/prompt_budget.dart';
import 'package:shelter/ai/analyzer.dart';

import 'package:shelter/retrieval/retriever.dart';

import 'fakes.dart';

String bigText(int i) =>
    'Avsnitt $i. ${List.filled(400, 'skyddsrumsfilter gastäthet').join(' ')}';

/// First call gives hits 1-5, the second 6-10.
class PagedRetriever implements Retriever {
  PagedRetriever(this.hits);
  final List<SearchHit> hits;
  var _calls = 0;

  @override
  Future<List<SearchHit>> retrieve(
    String query, {
    int limit = 10,
    Set<String>? sourceIds,
  }) async => hits.skip(5 * (_calls++ % 2)).take(5).toList();
}

void main() {
  final hits = [for (var i = 1; i <= 10; i++) hit('SR15:$i:1#1', bigText(i))];

  AgentAnalyzer analyzer(ScriptedEngine e, {int? ctx}) => AgentAnalyzer(
    engine: e,
    retriever: PagedRetriever(hits),
    sections: FakeSections({}),
    libraryVersion: testVersion,
    contextTokens: ctx == null ? null : () => ctx,
  );

  int tokens(EngineConversation c) =>
      PromptBudget.estimate(c.system) + PromptBudget.conversationTokens(c);

  Future<ScriptedEngine> run(int? ctx, List<String> citations) async {
    final e = ScriptedEngine(
      toolReplies: [
        searches(['filter', 'tätning']),
      ],
      jsonReplies: [
        answerJson(paragraphs: [('Svar.', citations)]),
      ],
    );
    await analyzer(e, ctx: ctx).ask(
      const AskRequest(
        question: 'Hur fungerar filtret?',
        thinkingLevel: ThinkingLevel.grundlig,
      ),
    );
    return e;
  }

  test('4096 budget with 10 large passages stays under budget', () async {
    final e = await run(4096, ['SR15:1:1#1']);
    final limit = 4096 - 1024;
    for (final c in [...e.toolTurns, ...e.jsonTurns]) {
      expect(tokens(c), lessThan(limit));
    }
  });

  test('top ranked passages survive, lowest are dropped', () async {
    final e = await run(2600, ['SR15:1:1#1']);
    final msg = (e.jsonTurns.single.messages.single as UserMessage).text;
    expect(msg, contains('[SR15:1:1#1]'));
    expect(msg, isNot(contains('[SR15:10:1#1]')));
    expect(msg, contains('…'));
  });

  test('citation to a dropped passage is rejected', () async {
    final e = ScriptedEngine(
      toolReplies: [
        searches(['filter', 'tätning']),
      ],
      jsonReplies: [
        answerJson(
          paragraphs: [
            ('Synlig.', ['SR15:1:1#1']),
            ('Borttappad.', ['SR15:10:1#1']),
          ],
        ),
      ],
    );
    final a = await analyzer(
      e,
      ctx: 2600,
    ).ask(const AskRequest(question: 'Hur fungerar filtret?'));
    expect(a.paragraphs.map((p) => p.text), ['Synlig.']);
    expect(a.droppedClaims, 1);
  });

  test('old history is dropped before passages', () {
    final r = AskRequest(
      question: 'Fråga?',
      history: [
        for (var i = 0; i < 6; i++)
          ChatTurn(ChatRole.user, 'Tidigare $i ${'x' * 2000}'),
      ],
    );
    final passages = [
      for (final h in hits.take(3))
        Passage(
          chunkId: h.chunkId,
          sectionId: h.sectionId,
          sectionTitle: h.sectionTitle,
          sourceId: h.sourceId,
          sourceTitle: 'SR 15',
          page: '1',
          pageIndex: 1,
          text: h.text,
          libraryVersion: testVersion,
        ),
    ];
    final fit = const PromptBudget(4096).fitAnswer(r, passages, '');
    expect(fit.ledger.passages, isNotEmpty);
    expect(fit.message, isNot(contains('Tidigare 0')));
  });

  test('without a budget nothing is trimmed (Gemini)', () async {
    final e = await run(null, ['SR15:10:1#1']);
    final msg = (e.jsonTurns.single.messages.single as UserMessage).text;
    expect(msg, contains('[SR15:10:1#1]'));
    expect(msg, isNot(contains('…')));
    final results = e.toolTurns.last.messages
        .whereType<ToolResultsMessage>()
        .first;
    expect(jsonEncode(results.results.first.response), isNot(contains('…')));
  });
}
