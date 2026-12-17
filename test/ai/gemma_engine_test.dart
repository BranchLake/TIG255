import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/gemma/gemma_engine.dart';
import 'package:shelter/ai/gemma/gemma_runtime.dart';

class FakeRuntime implements GemmaRuntime {
  FakeRuntime({this.supported = true, this.installed = true});

  bool supported;
  bool installed;
  final replies = <GemmaReply>[];
  Object? error;
  final requests = <GemmaRequest>[];

  @override
  bool get isSupportedHere => supported;

  @override
  Future<bool> isInstalled() async => installed;

  @override
  Future<GemmaReply> generate(GemmaRequest request) async {
    requests.add(request);
    if (error != null) throw error!;
    return replies.removeAt(0);
  }
}

const _search = ToolSpec(
  name: 'search_library',
  description: 'Sök',
  parameters: {'type': 'object'},
);

EngineConversation _conv() => EngineConversation(
  system: 'sys',
  messages: [const UserMessage('Hur stor ska ytan vara?')],
);

void main() {
  test('unavailable on unsupported device and when not installed', () async {
    final a = await GemmaEngine(FakeRuntime(supported: false)).availability();
    expect(a.isAvailable, isFalse);
    expect(a.reason, 'Stöds inte på den här enheten');
    final b = await GemmaEngine(FakeRuntime(installed: false)).availability();
    expect(b.isAvailable, isFalse);
    expect(b.reason, startsWith('Stöds inte på den här enheten'));
    expect(
      (await GemmaEngine(FakeRuntime()).availability()).isAvailable,
      isTrue,
    );
  });

  test('native tool calls pass through; thinking follows the level', () async {
    final rt = FakeRuntime()
      ..replies.add(
        const GemmaReply(
          toolCalls: [
            ToolCall(name: 'search_library', args: {'query': 'yta'}),
          ],
        ),
      );
    final msg = await GemmaEngine(rt)
        .toolTurn(_conv(), tools: [_search], thinking: ThinkingLevel.grundlig);
    expect(msg.toolCalls.single.args['query'], 'yta');
    expect(rt.requests.single.thinking, isTrue);
    expect(rt.requests.single.tools, hasLength(1));
  });

  test('Snabb turns thinking off', () async {
    final rt = FakeRuntime()..replies.add(const GemmaReply(text: 'klart'));
    final msg = await GemmaEngine(rt)
        .toolTurn(_conv(), tools: [_search], thinking: ThinkingLevel.snabb);
    expect(msg.text, 'klart');
    expect(msg.toolCalls, isEmpty);
    expect(rt.requests.single.thinking, isFalse);
  });

  test('tool call written as JSON text is parsed', () async {
    for (final text in [
      '{"name":"search_library","arguments":{"query":"filter"}}',
      '```json\n{"tool_call":{"name":"search_library","args":{"query":"filter"}}}\n```',
      'Jag söker. {"tool_calls":[{"function":{"name":"search_library","arguments":"{\\"query\\":\\"filter\\"}"}}]}',
    ]) {
      final rt = FakeRuntime()..replies.add(GemmaReply(text: text));
      final msg = await GemmaEngine(rt)
          .toolTurn(_conv(), tools: [_search], thinking: ThinkingLevel.snabb);
      expect(msg.toolCalls.single.name, 'search_library', reason: text);
      expect(msg.toolCalls.single.args['query'], 'filter', reason: text);
      expect(msg.text, isEmpty);
    }
  });

  test('unknown tool names and plain text are not tool calls', () {
    expect(
      GemmaEngine.parseToolCalls('{"name":"rm_rf","arguments":{}}', {'a'}),
      isEmpty,
    );
    expect(GemmaEngine.parseToolCalls('Bara text', {'a'}), isEmpty);
  });

  test('jsonTurn sends the schema without thinking and returns JSON', () async {
    final rt = FakeRuntime()
      ..replies.add(const GemmaReply(text: 'Här: {"status":"answered"}'));
    final json = await GemmaEngine(rt).jsonTurn(
      _conv(),
      schema: {'type': 'object'},
      thinking: ThinkingLevel.grundlig,
    );
    expect(json, '{"status":"answered"}');
    expect(rt.requests.single.jsonSchema, {'type': 'object'});
    expect(rt.requests.single.thinking, isFalse);
    expect(rt.requests.single.tools, isEmpty);
  });

  test(
    'jsonTurn without JSON is badResponse; native errors are Swedish',
    () async {
      final rt = FakeRuntime()..replies.add(const GemmaReply(text: 'inget'));
      await expectLater(
        GemmaEngine(rt).jsonTurn(
          _conv(),
          schema: {'type': 'object'},
          thinking: ThinkingLevel.snabb,
        ),
        throwsA(
          isA<AiException>().having(
            (e) => e.kind,
            'kind',
            AiErrorKind.badResponse,
          ),
        ),
      );
      rt.error = StateError('native');
      await expectLater(
        GemmaEngine(rt)
            .toolTurn(_conv(), tools: [], thinking: ThinkingLevel.snabb),
        throwsA(
          isA<AiException>()
              .having((e) => e.kind, 'kind', AiErrorKind.onDeviceError)
              .having((e) => e.message, 'message', contains('telefonen'))
              .having((e) => e.message, 'message', contains('(kod GEMMA-FEL)'))
              .having((e) => e.message, 'message', isNot(contains('tjänsten'))),
        ),
      );
    },
  );
}
