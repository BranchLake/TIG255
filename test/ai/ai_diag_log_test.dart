import 'dart:io';

import 'package:flutter_edge_ai/flutter_edge_ai.dart' as edge;
import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/gemma/edge_ai_runtime.dart';
import 'package:shelter/ai/gemma/gemma_engine.dart';
import 'package:shelter/ai/gemma/gemma_runtime.dart';
import 'package:shelter/diagnostics/diag_log.dart';

import '../agent/fakes.dart';

class _FailingRuntime implements GemmaRuntime {
  @override
  bool get isSupportedHere => true;

  @override
  Future<bool> isInstalled() async => true;

  @override
  Future<GemmaReply> generate(GemmaRequest request) async =>
      throw Exception('native boom');
}

const _secret = 'HEMLIGFRÅGA om dörren i källaren';

void main() {
  late Directory dir;
  late DiagLog previous;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('ai_diag_log_test');
    previous = DiagLog.instance;
    DiagLog.instance = DiagLog(directory: () async => dir, mirror: false);
    await DiagLog.instance.init();
  });

  tearDown(() {
    DiagLog.instance = previous;
    dir.deleteSync(recursive: true);
  });

  test('a Gemma failure is an error entry without the question', () async {
    final analyzer = AgentAnalyzer(
      engine: GemmaEngine(_FailingRuntime()),
      retriever: FakeRetriever([hit('SR15:1:1#1', 'Text.')]),
      sections: FakeSections({}),
      libraryVersion: testVersion,
      maxRounds: AgentAnalyzer.onDeviceMaxRounds,
      contextTokens: () => 4096,
    );
    await expectLater(
      analyzer.ask(
        const AskRequest(
          question: _secret,
          mode: AnalyzerMode.offline,
          ideaMode: true,
          history: [ChatTurn(ChatRole.user, _secret)],
        ),
      ),
      throwsA(isA<AiException>()),
    );
    final lines = DiagLog.instance.readLines();
    expect(
      lines,
      contains(' E/AI: Fråga misslyckades i sökfasen: GemmaEngine'),
    );
    expect(lines, contains('idéläge på'));
    expect(lines, contains('kontext 4096'));
    expect(lines, contains('onDeviceError kod GEMMA-FEL'));
    expect(lines, isNot(contains('HEMLIG')));
  });

  test('runtime turn and failure lines carry sizes and types, no text', () {
    final request = GemmaRequest(
      system: 'System.',
      messages: const [UserMessage(_secret)],
      jsonSchema: const {'type': 'object'},
    );
    final turn = EdgeAiGemmaRuntime.describeTurn(request, 8192);
    expect(turn, startsWith('svarsfas: gemma-4-e2b-it'));
    expect(turn, contains('AI-minne 8192'));
    expect(turn, contains('utdatatak 1024'));
    expect(turn, contains('tänkande av'));
    expect(turn, isNot(contains('HEMLIG')));

    EdgeAiGemmaRuntime.logFailure(
      'svarsfas',
      EdgeAiGemmaRuntime.mapError(
        const edge.IncompleteStructuredOutputException(
          'cut',
          end: edge.TurnEnd.outputLimit,
          partialText: _secret,
        ),
      ),
    );
    final lines = DiagLog.instance.readLines();
    expect(lines, contains('E/ShelterGemma: svarsfas misslyckades: '));
    expect(lines, contains('replyTooLong kod GEMMA-LÄNGD'));
    expect(lines, contains('IncompleteStructuredOutputException: cut'));
    expect(lines, isNot(contains('HEMLIG')));
  });
}
