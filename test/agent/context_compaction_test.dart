import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/agent/detail_steps.dart';
import 'package:shelter/agent/prompt_budget.dart';
import 'package:shelter/agent/year_guess.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/guide/step_list.dart';
import 'package:shelter/retrieval/retriever.dart';

import 'fakes.dart';

String bigText(int i) =>
    'Avsnitt $i. ${List.filled(400, 'skyddsrumsfilter gastäthet').join(' ')}';

/// Every search returns the same ten large hits.
class _AllHits implements Retriever {
  _AllHits(this.hits);
  final List<SearchHit> hits;
  final queries = <String>[];

  @override
  Future<List<SearchHit>> retrieve(
    String query, {
    int limit = 10,
    Set<String>? sourceIds,
  }) async {
    queries.add(query);
    return hits.take(limit).toList();
  }
}

/// Reports a full context, as Gemma does when the token estimate was too
/// low: for the first [toolOverflows] tool turns and [jsonOverflows] JSON
/// turns.
class _OverflowEngine extends ScriptedEngine {
  _OverflowEngine({
    this.toolOverflows = 0,
    this.jsonOverflows = 0,
    super.toolReplies,
    super.jsonReplies,
  });

  int toolOverflows;
  int jsonOverflows;
  final refusedTool = <EngineConversation>[];
  final refusedJson = <EngineConversation>[];

  static AiException get full =>
      AiException(AiErrorKind.contextFull, code: 'GEMMA-KONTEXT');

  @override
  Future<ModelMessage> toolTurn(
    EngineConversation conversation, {
    required List<ToolSpec> tools,
    required ThinkingLevel thinking,
  }) async {
    if (toolOverflows > 0) {
      toolOverflows--;
      // A copy: the analyzer may change the list afterwards.
      refusedTool.add(
        EngineConversation(
          system: conversation.system,
          messages: [...conversation.messages],
        ),
      );
      throw full;
    }
    return super.toolTurn(conversation, tools: tools, thinking: thinking);
  }

  @override
  Future<String> jsonTurn(
    EngineConversation conversation, {
    required Map<String, Object?> schema,
    required ThinkingLevel thinking,
  }) async {
    if (jsonOverflows > 0) {
      jsonOverflows--;
      refusedJson.add(conversation);
      throw full;
    }
    return super.jsonTurn(conversation, schema: schema, thinking: thinking);
  }
}

void main() {
  final hits = [for (var i = 1; i <= 10; i++) hit('SR15:$i:1#1', bigText(i))];
  late _AllHits retriever;

  setUp(() => retriever = _AllHits(hits));

  AgentAnalyzer analyzer(ScriptedEngine e, {int? ctx = 4096}) => AgentAnalyzer(
    engine: e,
    retriever: retriever,
    sections: FakeSections({}),
    libraryVersion: testVersion,
    maxRounds: AgentAnalyzer.onDeviceMaxRounds,
    contextTokens: ctx == null ? null : () => ctx,
  );

  int tokens(EngineConversation c) =>
      PromptBudget.estimate(c.system) + PromptBudget.conversationTokens(c);

  String text(EngineConversation c) => (c.messages.first as UserMessage).text;

  final longHistory = [
    for (var i = 0; i < 6; i++)
      ChatTurn(
        i.isEven ? ChatRole.user : ChatRole.assistant,
        'Tur $i. ${List.filled(120, 'ventilation och filter').join(' ')}',
      ),
  ];

  AskRequest question({List<ChatTurn> history = const []}) => AskRequest(
    question: 'Hur fungerar filtret?',
    thinkingLevel: ThinkingLevel.grundlig,
    mode: AnalyzerMode.offline,
    history: history,
  );

  group('answer phase', () {
    test('a full context is fitted again smaller and answered', () async {
      final e = _OverflowEngine(
        jsonOverflows: 1,
        toolReplies: [
          searches(['filter']),
        ],
        jsonReplies: [
          answerJson(
            paragraphs: [
              ('Filtret renar luften.', ['SR15:1:1#1']),
            ],
          ),
        ],
      );
      final a = analyzer(e);
      final answer = await a.ask(question());

      expect(answer.status, AnswerStatus.answered);
      expect(answer.paragraphs.single.citations.single.chunkId, 'SR15:1:1#1');
      expect(e.refusedJson, hasLength(1));
      expect(e.jsonTurns, hasLength(1));
      expect(
        tokens(e.jsonTurns.single),
        lessThan(tokens(e.refusedJson.single)),
      );
      expect(a.startLevel, 1);
    });

    test(
      'only the passages shown in the retried prompt can be cited',
      () async {
        final e = _OverflowEngine(
          jsonOverflows: 2,
          toolReplies: [
            searches(['filter']),
          ],
          jsonReplies: [
            answerJson(
              paragraphs: [
                ('Första.', ['SR15:1:1#1']),
                ('Sista.', ['SR15:10:1#1']),
              ],
            ),
          ],
        );
        final answer = await analyzer(e).ask(question());
        final shown = text(e.jsonTurns.single);
        expect(shown, contains('[SR15:1:1#1]'));
        expect(shown, isNot(contains('[SR15:10:1#1]')));
        expect(
          answer.paragraphs.expand((p) => p.citations).map((p) => p.chunkId),
          ['SR15:1:1#1'],
        );
      },
    );

    test(
      'still full at the smallest level: the error reaches the user',
      () async {
        final e = _OverflowEngine(
          jsonOverflows: 99,
          toolReplies: [
            searches(['filter']),
          ],
        );
        await expectLater(
          analyzer(e).ask(question()),
          throwsA(
            isA<AiException>().having(
              (x) => x.kind,
              'kind',
              AiErrorKind.contextFull,
            ),
          ),
        );
        expect(e.refusedJson, hasLength(AgentAnalyzer.compactionScales.length));
      },
    );
  });

  group('tool phase', () {
    test('a full first turn is retried with compacted history', () async {
      final e = _OverflowEngine(
        toolOverflows: 1,
        toolReplies: [
          searches(['filter']),
        ],
        jsonReplies: [
          answerJson(
            paragraphs: [
              ('Svar.', ['SR15:1:1#1']),
            ],
          ),
        ],
      );
      final answer = await analyzer(e).ask(question(history: longHistory));
      expect(answer.status, AnswerStatus.answered);
      expect(e.refusedTool, hasLength(1));
      // The retry is the first turn the engine answered; its question
      // message (with the history) is smaller. (The recorded conversation
      // grows afterwards, so only its first message is compared.)
      expect(
        text(e.toolTurns.first).length,
        lessThan(text(e.refusedTool.single).length),
      );
      expect(text(e.toolTurns.first), contains('Hur fungerar filtret?'));
    });

    test('a full turn after a search answers with what was found', () async {
      var turn = 0;
      final e = _OverflowEngine(
        jsonReplies: [
          answerJson(
            paragraphs: [
              ('Svar.', ['SR15:1:1#1']),
            ],
          ),
        ],
      );
      final a = AgentAnalyzer(
        engine: _AfterFirst(e, () => turn++),
        retriever: retriever,
        sections: FakeSections({}),
        libraryVersion: testVersion,
        maxRounds: AgentAnalyzer.onDeviceMaxRounds,
        // Room for a second turn after the first search result.
        contextTokens: () => 8192,
      );
      final answer = await a.ask(question());
      expect(answer.status, AnswerStatus.answered);
      expect(retriever.queries, ['filter']);
      expect(e.jsonTurns, hasLength(1));
      expect(a.startLevel, 1);
    });

    test('full at every level: searches the question itself', () async {
      final e = _OverflowEngine(
        toolOverflows: 99,
        jsonReplies: [
          answerJson(
            paragraphs: [
              ('Svar.', ['SR15:1:1#1']),
            ],
          ),
        ],
      );
      final answer = await analyzer(e).ask(question());
      expect(e.refusedTool, hasLength(AgentAnalyzer.compactionScales.length));
      expect(retriever.queries, ['Hur fungerar filtret?']);
      expect(answer.status, AnswerStatus.answered);
      expect(answer.searchesUsed, 1);
    });

    test('older search results are compacted to make room', () async {
      final e = ScriptedEngine(
        toolReplies: [
          searches(['filter']),
          searches(['tätning']),
          searches(['ventil']),
        ],
      );
      await analyzer(e, ctx: 8192).ask(question());
      expect(e.toolTurns.length, greaterThan(2));
      final last = e.toolTurns.last.messages;
      final results = last.whereType<ToolResultsMessage>().toList();
      // The newest result keeps more than the older, compacted ones.
      int size(ToolResultsMessage m) => PromptBudget.messageTokens(m);
      expect(size(results.first), lessThan(size(results.last)));
      expect(
        size(results.first),
        lessThanOrEqualTo(PromptBudget.compactResultTokens + 20),
      );
    });
  });

  group('learning', () {
    test(
      'starts smaller after an overflow, relaxes after calm questions',
      () async {
        final e = _OverflowEngine(jsonOverflows: 1);
        final a = analyzer(e);
        await a.ask(question());
        expect(a.startLevel, 1);
        for (var i = 0; i < AgentAnalyzer.relaxAfter; i++) {
          await a.ask(question());
        }
        expect(a.startLevel, 0);
      },
    );

    test('a new AI-minne size starts over', () async {
      var ctx = 4096;
      final e = _OverflowEngine(jsonOverflows: 1);
      final a = AgentAnalyzer(
        engine: e,
        retriever: retriever,
        sections: FakeSections({}),
        libraryVersion: testVersion,
        contextTokens: () => ctx,
      );
      await a.ask(question());
      expect(a.startLevel, 1);
      ctx = 8192;
      await a.ask(question());
      expect(a.startLevel, 0);
    });

    test('without a context limit (online) nothing is retried', () async {
      final e = _OverflowEngine(jsonOverflows: 1);
      await expectLater(
        analyzer(e, ctx: null).ask(question()),
        throwsA(isA<AiException>()),
      );
      expect(e.refusedJson, hasLength(1));
      expect(e.jsonTurns, isEmpty);
    });
  });

  group('detail steps', () {
    // Three sections of about 4 000 tokens each, as on a long guide step.
    final step = GuideStep(
      id: 'sr15.test',
      phaseId: 'fas',
      order: 1,
      title: 'Fyll vattenkärlen',
      sourceIds: ['SR15:1:1', 'SR15:2:1', 'SR15:3:1'],
    );
    final sections = FakeSections({
      for (var i = 1; i <= 3; i++) 'SR15:$i:1': [bigText(i)],
    });
    final limit = 4096 - 1024;

    DetailStepGenerator generator(ChatEngine e, {int? ctx = 4096}) =>
        DetailStepGenerator(
          engine: e,
          retriever: retriever,
          sections: sections,
          contextTokens: ctx == null ? null : () => ctx,
        );

    String stepsJson(List<String> cites) => jsonEncode({
      'steps': [
        for (final c in cites)
          {
            'text': 'Fyll kärlen med vatten.',
            'citations': [c],
          },
      ],
    });

    test('long sections are fitted into the context', () async {
      final e = ScriptedEngine(
        jsonReplies: [
          stepsJson(['SR15:1:1#1']),
        ],
      );
      final steps = await generator(e).generate(step);
      expect(steps, hasLength(1));
      for (final c in [...e.toolTurns, ...e.jsonTurns]) {
        expect(tokens(c), lessThan(limit));
      }
    });

    test('without a limit the sections go in whole', () async {
      final e = ScriptedEngine(
        jsonReplies: [
          stepsJson(['SR15:1:1#1']),
        ],
      );
      await generator(e, ctx: null).generate(step);
      expect(text(e.jsonTurns.single), contains(bigText(3).substring(0, 200)));
      expect(tokens(e.jsonTurns.single), greaterThan(limit));
    });

    test('a full tool turn writes the steps from the step sources', () async {
      final e = _OverflowEngine(
        toolOverflows: 1,
        jsonReplies: [
          stepsJson(['SR15:1:1#1']),
        ],
      );
      final steps = await generator(e).generate(step);
      expect(steps, hasLength(1));
      expect(e.toolTurns, isEmpty);
    });

    test('a full JSON turn is retried smaller; unseen passages are not '
        'citable', () async {
      final e = _OverflowEngine(
        jsonOverflows: 2,
        jsonReplies: [
          stepsJson(['SR15:1:1#1', 'SR15:3:1#1']),
        ],
      );
      final steps = await generator(e).generate(step);
      expect(e.refusedJson, hasLength(2));
      expect(tokens(e.jsonTurns.single), lessThan(tokens(e.refusedJson.first)));
      final shown = text(e.jsonTurns.single);
      final cited = steps.expand((s) => s.citations).map((p) => p.chunkId);
      for (final c in cited) {
        expect(shown, contains(c));
      }
      expect(cited, contains('SR15:1:1#1'));
    });

    test(
      'still full at the smallest level: the error reaches the user',
      () async {
        final e = _OverflowEngine(jsonOverflows: 99);
        await expectLater(
          generator(e).generate(step),
          throwsA(
            isA<AiException>().having(
              (x) => x.kind,
              'kind',
              AiErrorKind.contextFull,
            ),
          ),
        );
      },
    );
  });

  group('year guess', () {
    YearGuesser guesser(ChatEngine e) => YearGuesser(
      engine: e,
      retriever: retriever,
      sections: FakeSections({}),
      libraryVersion: testVersion,
      currentYear: 2026,
      contextTokens: () => 4096,
    );

    final rangesJson = jsonEncode({
      'ranges': [
        {
          'from': 1980,
          'to': 1990,
          'level': 'hog',
          'evidence': 'Dörrtyp som användes under perioden.',
          'citations': ['SR15:1:1#1'],
        },
      ],
    });

    test('search results and passages fit in the context', () async {
      final e = ScriptedEngine(
        toolReplies: [
          searches(['dörr']),
          searches(['filter']),
        ],
        jsonReplies: [rangesJson],
      );
      final result = await guesser(e).guess('Tjock stålgasdörr');
      expect(result.guesses, hasLength(1));
      for (final c in [...e.toolTurns, ...e.jsonTurns]) {
        expect(tokens(c), lessThan(4096 - 1024));
      }
    });

    test('a full context is retried smaller and answered', () async {
      final e = _OverflowEngine(
        jsonOverflows: 1,
        toolReplies: [
          searches(['dörr']),
        ],
        jsonReplies: [rangesJson],
      );
      final result = await guesser(e).guess('Tjock stålgasdörr');
      expect(result.guesses, hasLength(1));
      expect(e.refusedJson, hasLength(1));
    });

    test('a full tool turn answers with what was found', () async {
      var turn = 0;
      final inner = ScriptedEngine(jsonReplies: [rangesJson]);
      final result = await guesser(_AfterFirst(inner, () => turn++))
          .guess('Tjock stålgasdörr');
      expect(result.guesses, hasLength(1));
      expect(retriever.queries, ['filter']);
    });
  });

  group('PromptBudget', () {
    test('trimHistory shortens turns before it drops them', () {
      final full = PromptBudget.trimHistory(
        question(history: longHistory),
        1 << 20,
      );
      expect(full.history, hasLength(6));

      final fullCost = PromptBudget.estimate(
        full.history.map((t) => t.text).join(),
      );
      final r = PromptBudget.trimHistory(
        question(history: longHistory),
        fullCost ~/ 2,
      );
      expect(r.history, hasLength(6));
      expect(
        r.history.every(
          (t) => t.text.length <= PromptBudget.historyTurnChars.first + 2,
        ),
        isTrue,
      );
    });

    test(
      'trimHistory drops the oldest turns when shortening is not enough',
      () {
        final r = PromptBudget.trimHistory(question(history: longHistory), 200);
        expect(r.history.length, lessThan(6));
        expect(r.question, 'Hur fungerar filtret?');
      },
    );

    test('compactToolResults keeps the newest result and the ids', () {
      Map<String, Object?> result(int i) => {
        'passages': [
          for (var k = 0; k < 5; k++)
            {'chunkId': 'SR15:$i:$k#1', 'text': bigText(k)},
        ],
      };
      final c = EngineConversation(
        system: 's',
        messages: [
          const UserMessage('q'),
          for (var i = 0; i < 3; i++)
            ToolResultsMessage([
              ToolResult(name: 'search_library', response: result(i)),
            ]),
        ],
      );
      final newest = c.messages.last;
      final saved = PromptBudget.compactToolResults(c);
      expect(saved, greaterThan(0));
      expect(identical(c.messages.last, newest), isTrue);
      final first = c.messages[1] as ToolResultsMessage;
      final passages = first.results.single.response['passages'] as List;
      expect((passages.first as Map)['chunkId'], 'SR15:0:0#1');
    });
  });
}

/// Searches once, then reports a full context on every later tool turn.
class _AfterFirst implements ChatEngine {
  _AfterFirst(this.inner, this.nextTurn);
  final ScriptedEngine inner;
  final int Function() nextTurn;

  @override
  Future<EngineAvailability> availability() => inner.availability();

  @override
  Future<ModelMessage> toolTurn(
    EngineConversation conversation, {
    required List<ToolSpec> tools,
    required ThinkingLevel thinking,
  }) async {
    if (nextTurn() == 0) return searches(['filter']);
    throw _OverflowEngine.full;
  }

  @override
  Future<String> jsonTurn(
    EngineConversation conversation, {
    required Map<String, Object?> schema,
    required ThinkingLevel thinking,
  }) => inner.jsonTurn(conversation, schema: schema, thinking: thinking);
}
