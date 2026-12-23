import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/agent/prompt_budget.dart';
import 'package:shelter/agent/tools.dart';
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
    final e = await run(2800, ['SR15:1:1#1']);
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
      ctx: 2800,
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

  group('the best source stays whole', () {
    Passage passage(int i, int chars) => Passage(
      chunkId: 'SR15:$i:1#1',
      sectionId: 'SR15:$i:1',
      sectionTitle: 'x',
      sourceId: 'SR15',
      sourceTitle: 'SR 15',
      page: '1',
      pageIndex: 1,
      text: ('ord$i ' * chars).substring(0, chars - 1),
      libraryVersion: testVersion,
    );

    test('the lowest are shortened or dropped', () {
      final all = [for (var i = 1; i <= 5; i++) passage(i, 1000)];
      final (shown, texts) = PromptBudget.fitPassages(all, 1200);
      expect(texts.take(2), [all[0].text, all[1].text]);
      expect(shown, hasLength(3));
      expect(texts[2], endsWith('…'));
      expect(PromptBudget.fitPassages(all, 100000).$2, [
        for (final p in all) p.text,
      ]);
    });

    test('a long passage in the middle does not push out the next', () {
      final all = [
        passage(1, 400),
        passage(2, 400),
        passage(3, 3000),
        passage(4, 600),
      ];
      final (shown, texts) = PromptBudget.fitPassages(all, 1200);
      expect(shown, hasLength(4));
      expect(texts[2], endsWith('…'));
      expect(
        [texts[0], texts[1], texts[3]],
        [all[0].text, all[1].text, all[3].text],
      );
    });

    test('a first hit too big for the room leaves space for a second', () {
      final (shown, texts) = PromptBudget.fitPassages([
        passage(1, 9000),
        passage(2, 9000),
      ], 1000);
      expect(shown, hasLength(2));
      expect(texts[0].length, greaterThan(texts[1].length));
      expect(texts[1].length, greaterThan(PromptBudget.minPassageChars - 20));
    });

    test('tool results too, within the budget', () {
      final all = [for (var i = 1; i <= 5; i++) passage(i, 1000)];
      final fit = PromptBudget.fitToolResponse({
        'passages': [for (final p in all) p.toToolJson()],
      }, 1300);
      final texts = [
        for (final p in fit['passages']! as List) (p as Map)['text'],
      ];
      expect(texts.first, all.first.text);
      expect(texts.length, inInclusiveRange(2, 4));
      expect(
        PromptBudget.estimate(jsonEncode(fit)),
        lessThanOrEqualTo(1300),
      );
    });

    test('a passage both searches found comes first', () {
      final ledger = RetrievalLedger()
        ..addResult([passage(1, 50), passage(2, 50), passage(3, 50)])
        ..addResult([passage(4, 50), passage(3, 50)]);
      expect(
        ledger.ranked.map((p) => p.chunkId),
        [3, 1, 4, 2].map((i) => 'SR15:$i:1#1'),
      );
      expect(ledger.passages.first.chunkId, 'SR15:1:1#1');
    });
  });
}
