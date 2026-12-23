import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/ai/analyzer.dart';

import 'fakes.dart';

Future<int> rounds(ThinkingLevel level, {bool gemma = false}) async {
  final engine = ScriptedEngine(
    onToolTurn: (c, t) => const ModelMessage(
      toolCalls: [
        ToolCall(id: 'g', name: 'get_section', args: {'sourceId': 'x'}),
      ],
    ),
  );
  final a = AgentAnalyzer(
    engine: engine,
    retriever: FakeRetriever(defaultHits),
    sections: FakeSections({}),
    libraryVersion: testVersion,
    maxRounds: gemma ? AgentAnalyzer.onDeviceMaxRounds : null,
  );
  await a.ask(AskRequest(question: 'Vatten?', thinkingLevel: level));
  return engine.toolTurns.length;
}

void main() {
  test('Gemma: Snabb at most 3 rounds, Grundlig at most 13', () async {
    expect(await rounds(ThinkingLevel.snabb, gemma: true), 3);
    expect(await rounds(ThinkingLevel.grundlig, gemma: true), 13);
  });

  group('Gemma, Snabb: get_section costs no search', () {
    const section = ModelMessage(
      toolCalls: [
        ToolCall(name: 'get_section', args: {'id': 'SR15:9:9'}),
      ],
    );
    Future<(ScriptedEngine, FakeRetriever, AgentAnswer)> run(
      List<ModelMessage> replies, {
      String question = 'Vatten?',
      List<AskPhoto> photos = const [],
    }) async {
      final engine = ScriptedEngine(toolReplies: replies);
      final retriever = FakeRetriever(defaultHits);
      final answer = await AgentAnalyzer(
        engine: engine,
        retriever: retriever,
        sections: FakeSections({
          'SR15:9:9': ['Hela avsnittet.'],
        }),
        libraryVersion: testVersion,
        maxRounds: AgentAnalyzer.onDeviceMaxRounds,
      ).ask(
        AskRequest(
          question: question,
          photos: photos,
          mode: AnalyzerMode.offline,
        ),
      );
      return (engine, retriever, answer);
    }

    String prompt(ScriptedEngine e) =>
        (e.jsonTurns.single.messages.single as UserMessage).text;

    test('between the searches', () async {
      final (e, r, _) = await run([
        searches(['a']),
        section,
        searches(['b']),
      ]);
      expect(r.queries, ['a', 'b']);
      expect(e.toolTurns, hasLength(3));
    });

    test('after the last search', () async {
      final (e, r, _) = await run([
        searches(['a']),
        searches(['b']),
        section,
      ]);
      expect(r.queries, ['a', 'b']);
      expect(prompt(e), contains('Hela avsnittet.'));
    });

    test('no search at all: the question itself is searched', () async {
      final (e, r, a) = await run([const ModelMessage(text: 'Klar.')]);
      expect(r.queries, ['Vatten?']);
      expect(a.searchesUsed, 1);
      expect(prompt(e), contains('Hämtade avsnitt (de enda'));
    });

    test('a photo without a question is not searched', () async {
      final (_, r, _) = await run(
        [],
        question: ' ',
        photos: [
          AskPhoto(bytes: Uint8List.fromList([1])),
        ],
      );
      expect(r.queries, isEmpty);
    });

    test('off topic stays off topic', () async {
      final answer = await AgentAnalyzer(
        engine: ScriptedEngine(jsonReplies: [answerJson(status: 'off_topic')]),
        retriever: FakeRetriever(defaultHits),
        sections: FakeSections({}),
        libraryVersion: testVersion,
      ).ask(const AskRequest(question: 'Hur bakar jag bullar?'));
      expect(answer.status, AnswerStatus.offTopic);
      expect(answer.sources, isEmpty);
    });
  });

  test('Default (Gemini) is unchanged: search cap plus 3', () async {
    expect(await rounds(ThinkingLevel.snabb), 3 + AgentAnalyzer.extraRounds);
  });
}
