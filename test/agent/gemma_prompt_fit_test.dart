// Measures the prompts the agent really assembles for on-device Gemma and
// checks they fit its context window with a margin over PromptBudget's own
// estimate: here a token is 2,5 chars (the budget assumes 3), and every
// message pays a chat-template overhead.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/agent/answer_schema.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:sqlite3/sqlite3.dart';

import 'fakes.dart';

/// Pessimistic token count.
int pess(String s) => (s.length / 2.5).ceil();

const templateTokensPerMessage = 12;
const outputTokens = 1024;

/// Every turn leaves at least 5 % of the context window free.
const contextShare = 0.95;

/// The worst-case answer JSON uses at most 85 % of the output cap.
const outputShare = 0.85;

int messageChars(EngineMessage m) => switch (m) {
  UserMessage(:final text) => text.length,
  ModelMessage(:final text, :final toolCalls) =>
    text.length + jsonEncode([for (final c in toolCalls) c.args]).length,
  ToolResultsMessage(:final results) => jsonEncode([
    for (final r in results) r.response,
  ]).length,
};

int conversationPess(EngineConversation c) =>
    pess(c.system) +
    c.messages.fold(
      0,
      (n, m) =>
          n +
          (messageChars(m) / 2.5).ceil() +
          templateTokensPerMessage +
          (m is UserMessage ? 300 * m.photos.length : 0),
    );

String bigText(int i) =>
    'Avsnitt $i. ${List.filled(300, 'skyddsrumsfilter gastäthet SR15:7:41').join(' ')}';

void main() {
  test('worst-case on-device answer JSON is within 85 % of the cap', () {
    for (final idea in [false, true]) {
      for (final photos in [false, true]) {
        final schema = answerSchema(
          ideaMode: idea,
          onDevice: true,
          photos: photos,
        );
        final tokens = pess('x' * worstCaseChars(schema));
        expect(
          tokens,
          lessThanOrEqualTo(outputTokens * outputShare),
          reason: 'Idéläge $idea, foto $photos: $tokens tokens',
        );
      }
    }
  });

  test('chunk-id bounds fit the longest id in the library', () {
    final db = sqlite3.open(
      'assets/library/library.sqlite',
      mode: OpenMode.readOnly,
    );
    addTearDown(db.close);
    final longest =
        db.select('SELECT max(length(id)) AS n FROM chunks').first['n'] as int;
    for (final path in [
      '/paragraphs/citations/*',
      '/quotes/chunkId',
      '/conflict/firstChunkId',
      '/conflict/secondChunkId',
    ]) {
      expect(onDeviceSchemaBounds[path], greaterThanOrEqualTo(longest));
    }
    expect(
      onDevicePhotoBounds['/photo_checks/citations/*'],
      greaterThanOrEqualTo(longest),
    );
  });

  final hits = [for (var i = 1; i <= 10; i++) hit('SR15:$i:1#1', bigText(i))];

  for (final ctx in [4096, 8192]) {
    for (final level in ThinkingLevel.values) {
      for (final idea in [false, true]) {
        test(
          'ctx $ctx, ${level.name}, Idéläge $idea: every turn fits',
          () async {
            final sent = <int>[];
            final e = _SchemaEngine(
              onToolTurn: (c, turn) {
                sent.add(conversationPess(c));
                return searches(['filter $turn', 'tätning']);
              },
              jsonReplies: [
                answerJson(
                  paragraphs: [
                    ('Svar.', ['SR15:1:1#1']),
                  ],
                ),
              ],
            );
            await AgentAnalyzer(
              engine: e,
              retriever: FakeRetriever(hits),
              sections: FakeSections({}),
              libraryVersion: testVersion,
              maxRounds: AgentAnalyzer.onDeviceMaxRounds,
              contextTokens: () => ctx,
            ).ask(
              AskRequest(
                question:
                    'Hur tätar jag dörren och vad gäller för filtret '
                    'om strömmen går?',
                thinkingLevel: level,
                mode: AnalyzerMode.offline,
                ideaMode: idea,
                history: [
                  for (var i = 0; i < 6; i++)
                    ChatTurn(
                      i.isEven ? ChatRole.user : ChatRole.assistant,
                      'Tidigare $i ${'svar om skyddsrum ' * 40}',
                    ),
                ],
              ),
            );
            expect(e.toolTurns, isNotEmpty, reason: 'the model may search');
            for (var i = 0; i < sent.length; i++) {
              final specs = pess(
                jsonEncode([
                  for (final s in e.toolSpecs[i])
                    {
                      'name': s.name,
                      'description': s.description,
                      'parameters': s.parameters,
                    },
                ]),
              );
              final used = sent[i] + specs + outputTokens;
              expect(
                used,
                lessThanOrEqualTo(ctx * contextShare),
                reason: 'tool turn $i: $used',
              );
            }
            final json = e.jsonTurns.single;
            expect(
              e.schemas.single,
              answerSchema(ideaMode: idea, onDevice: true),
            );
            final schema = pess(jsonEncode(e.schemas.single));
            final used = conversationPess(json) + schema + outputTokens;
            expect(
              used,
              lessThanOrEqualTo(ctx * contextShare),
              reason: 'answer turn: $used',
            );
            // The answer still shows at least one passage.
            expect(
              (json.messages.single as UserMessage).text,
              contains('[SR15:1:1#1]'),
            );
          },
        );
      }
    }
  }
}

/// Also records the schema of each JSON turn.
class _SchemaEngine extends ScriptedEngine {
  _SchemaEngine({super.onToolTurn, super.jsonReplies});

  final schemas = <Map<String, Object?>>[];

  @override
  Future<String> jsonTurn(
    EngineConversation conversation, {
    required Map<String, Object?> schema,
    required ThinkingLevel thinking,
  }) {
    schemas.add(schema);
    return super.jsonTurn(conversation, schema: schema, thinking: thinking);
  }
}

/// The longest JSON [node] allows: every array full, every string at its
/// limit, with quotes, keys, commas and braces.
int worstCaseChars(Map<String, Object?> node, [String key = 'x']) {
  final quoted = key.length + 3; // "key":
  return switch (node['type']) {
    'object' =>
      quoted +
          2 +
          (node['properties'] as Map).entries.fold<int>(
            0,
            (n, e) =>
                n + worstCaseChars(e.value as Map<String, Object?>, e.key) + 1,
          ),
    'array' =>
      quoted +
          2 +
          (node['maxItems'] as int) *
              (worstCaseChars(node['items'] as Map<String, Object?>, '') - 2),
    'string' when node['enum'] != null =>
      quoted +
          2 +
          (node['enum'] as List).fold<int>(
            0,
            (n, v) => (v as String).length > n ? v.length : n,
          ),
    'string' => quoted + 2 + (node['maxLength'] as int),
    _ => quoted + 10,
  };
}
