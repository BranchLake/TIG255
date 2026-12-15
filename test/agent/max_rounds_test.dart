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
  test('Gemma: Snabb at most 2 rounds, Grundlig at most 10', () async {
    expect(await rounds(ThinkingLevel.snabb, gemma: true), 2);
    expect(await rounds(ThinkingLevel.grundlig, gemma: true), 10);
  });

  test('Default (Gemini) is unchanged: search cap plus 3', () async {
    expect(await rounds(ThinkingLevel.snabb), 3 + AgentAnalyzer.extraRounds);
  });
}
