import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/agent/answer_schema.dart';
import 'package:shelter/agent/tools.dart';
import 'package:shelter/ai/analyzer.dart';

import 'fakes.dart';

void main() {
  group('tool loop', () {
    test(
      'runs tools, then a separate structured call with the passages',
      () async {
        final retriever = FakeRetriever(defaultHits);
        final engine = ScriptedEngine(
          toolReplies: [
            searches(['vattenkärl']),
            const ModelMessage(text: 'Hittade avsnittet om vattenkärl.'),
          ],
          jsonReplies: [
            answerJson(
              paragraphs: [
                (
                  'Vattenkärlen ska fyllas upp.',
                  ['MCF0197:iordningstallande:vattenkarl#1'],
                ),
              ],
            ),
          ],
        );
        final answer = await analyzerWith(
          engine,
          retriever: retriever,
        ).ask(const AskRequest(question: 'Hur hanteras vattenkärlen?'));

        expect(retriever.queries, ['vattenkärl']);
        expect(engine.toolTurns, hasLength(2));
        expect(engine.toolSpecs.first.map((t) => t.name), [
          'search_library',
          'get_section',
        ]);
        // The second tool turn sees the call and its result.
        final messages = engine.toolTurns[1].messages;
        expect(messages[1], isA<ModelMessage>());
        final results = (messages[2] as ToolResultsMessage).results.single;
        expect(results.callId, 'c0');
        final passages = results.response['passages'] as List;
        expect(
          (passages.first as Map)['chunkId'],
          'MCF0197:iordningstallande:vattenkarl#1',
        );
        expect((passages.first as Map)['libraryVersion'], testVersion);
        expect((passages.first as Map)['page'], '10');
        expect(results.response['searchesLeft'], 2);

        // Phase two: a fresh conversation with every retrieved passage.
        final json = engine.jsonTurns.single;
        expect(json.system, contains('JSON'));
        final user = (json.messages.single as UserMessage).text;
        expect(user, contains('[MCF0197:iordningstallande:vattenkarl#1]'));
        expect(user, contains('Hittade avsnittet om vattenkärl.'));

        expect(answer.status, AnswerStatus.answered);
        expect(answer.paragraphs.single.text, 'Vattenkärlen ska fyllas upp.');
        expect(
          answer.sources.single.chunkId,
          'MCF0197:iordningstallande:vattenkarl#1',
        );
      },
    );

    test(
      'get_section returns the chunks and records them as retrieved',
      () async {
        final engine = ScriptedEngine(
          toolReplies: [
            const ModelMessage(
              toolCalls: [
                ToolCall(name: 'get_section', args: {'id': 'SR15:7:41'}),
                ToolCall(name: 'get_section', args: {'id': 'SR15:9:99'}),
              ],
            ),
          ],
          jsonReplies: [
            answerJson(
              paragraphs: [
                ('Del två gäller.', ['SR15:7:41#2']),
              ],
            ),
          ],
        );
        final answer = await analyzerWith(engine)
            .ask(const AskRequest(question: 'Vad står i 7:41?'));
        final results =
            (engine.toolTurns[1].messages[2] as ToolResultsMessage).results;
        expect((results[0].response['passages'] as List), hasLength(2));
        expect(results[1].response['error'], contains('finns inte'));
        expect(
          answer.paragraphs.single.citations.single.chunkId,
          'SR15:7:41#2',
        );
      },
    );

    test('an unknown tool gets an error result, not a crash', () async {
      final engine = ScriptedEngine(
        toolReplies: [
          const ModelMessage(
            toolCalls: [ToolCall(name: 'find_similar_images')],
          ),
        ],
      );
      final answer = await analyzerWith(engine)
          .ask(const AskRequest(question: 'Vad är detta?'));
      final r = (engine.toolTurns[1].messages[2] as ToolResultsMessage)
          .results
          .single;
      expect(r.response['error'], contains('Okänt verktyg'));
      expect(answer.text, 'Hittade inget i källorna');
    });

    test('thinking level is passed to the engine', () async {
      final engine = ScriptedEngine();
      await analyzerWith(engine).ask(
        const AskRequest(
          question: 'Fråga',
          thinkingLevel: ThinkingLevel.grundlig,
        ),
      );
      expect(engine.thinking.single, ThinkingLevel.grundlig);
    });

    test('photos go to both phases as images', () async {
      final engine = ScriptedEngine();
      final photo = AskPhoto(bytes: Uint8List.fromList([1, 2, 3]));
      await analyzerWith(engine)
          .ask(AskRequest(question: 'Vad är detta?', photos: [photo]));
      expect((engine.toolTurns.single.messages.first as UserMessage).photos, [
        photo,
      ]);
      expect((engine.jsonTurns.single.messages.first as UserMessage).photos, [
        photo,
      ]);
    });

    test('chat history is included in the user message', () async {
      final engine = ScriptedEngine();
      await analyzerWith(engine).ask(
        const AskRequest(
          question: 'Och toaletterna?',
          history: [
            ChatTurn(ChatRole.user, 'Hur många vattenkärl?'),
            ChatTurn(ChatRole.assistant, 'Det står i 7:41.'),
          ],
        ),
      );
      final text = (engine.toolTurns.single.messages.first as UserMessage).text;
      expect(text, contains('Användaren: Hur många vattenkärl?'));
      expect(text, contains('Fråga: Och toaletterna?'));
    });
  });

  group('loop caps (README §3)', () {
    test('searchCap per level and mode', () {
      expect(searchCap(ThinkingLevel.snabb, AnalyzerMode.online), 3);
      expect(searchCap(ThinkingLevel.snabb, AnalyzerMode.offline), 2);
      expect(searchCap(ThinkingLevel.grundlig, AnalyzerMode.online), 10);
      expect(searchCap(ThinkingLevel.grundlig, AnalyzerMode.offline), 10);
    });

    for (final (level, mode, cap) in [
      (ThinkingLevel.snabb, AnalyzerMode.online, 3),
      (ThinkingLevel.snabb, AnalyzerMode.offline, 2),
      (ThinkingLevel.grundlig, AnalyzerMode.online, 10),
      (ThinkingLevel.grundlig, AnalyzerMode.offline, 10),
    ]) {
      test(
        '${level.name}/${mode.name}: at most $cap searches, then the answer',
        () async {
          final retriever = FakeRetriever(defaultHits);
          // A model that never stops searching.
          final engine = ScriptedEngine(
            onToolTurn: (_, turn) => searches(['sök $turn']),
          );
          final answer = await analyzerWith(engine, retriever: retriever).ask(
            AskRequest(question: 'Fråga', thinkingLevel: level, mode: mode),
          );
          expect(retriever.queries, hasLength(cap));
          // One more turn after the last search, for get_section.
          expect(engine.toolTurns, hasLength(cap + 1));
          expect(engine.jsonTurns, hasLength(1));
          expect(answer.searchesUsed, cap);
          expect(answer.searchCap, cap);
          expect(
            engine.toolTurns.first.system,
            contains('högst $cap sökningar'),
          );
        },
      );
    }

    test('extra searches in one turn are refused, not run', () async {
      final retriever = FakeRetriever(defaultHits);
      final engine = ScriptedEngine(
        toolReplies: [
          searches(['a', 'b', 'c', 'd', 'e']),
        ],
      );
      await analyzerWith(
        engine,
        retriever: retriever,
      ).ask(const AskRequest(question: 'Fråga'));
      expect(retriever.queries, ['a', 'b', 'c']);
      expect(engine.toolTurns, hasLength(2));
    });

    test(
      'get_section does not count as a search, but rounds are bounded',
      () async {
        final engine = ScriptedEngine(
          onToolTurn: (_, _) => const ModelMessage(
            toolCalls: [
              ToolCall(name: 'get_section', args: {'id': 'SR15:7:41'}),
            ],
          ),
        );
        final answer = await analyzerWith(engine)
            .ask(const AskRequest(question: 'Fråga'));
        expect(engine.toolTurns, hasLength(3 + AgentAnalyzer.extraRounds));
        // No search by the model: the app searches the question once.
        expect(answer.searchesUsed, 1);
      },
    );
  });

  group('answer phase', () {
    test('bad JSON is retried once, then a Swedish error', () async {
      final engine = ScriptedEngine(jsonReplies: ['inte json', '{"x":1}']);
      await expectLater(
        analyzerWith(engine).ask(const AskRequest(question: 'Fråga')),
        throwsA(
          isA<AiException>()
              .having((e) => e.kind, 'kind', AiErrorKind.badResponse)
              .having(
                (e) => e.message,
                'message',
                'AI-tjänsten gav ett oväntat svar. Försök igen.',
              ),
        ),
      );
      expect(engine.jsonTurns, hasLength(2));
    });

    test('a retry that succeeds is used', () async {
      final engine = ScriptedEngine(
        toolReplies: [
          searches(['vattenkärl']),
        ],
        jsonReplies: [
          'trasigt',
          answerJson(
            paragraphs: [
              ('Fyll kärlen.', ['SR15:7:41#1']),
            ],
          ),
        ],
      );
      final answer = await analyzerWith(engine)
          .ask(const AskRequest(question: 'Fråga'));
      expect(answer.status, AnswerStatus.answered);
    });

    test('DraftAnswer tolerates a ```json fence', () {
      final d = DraftAnswer.parse(
        '```json\n{"status":"off_topic","paragraphs":[]}\n```',
      );
      expect(d.status, 'off_topic');
    });
  });

  group('library version stamp', () {
    for (final (name, json) in [
      (
        'answered',
        answerJson(
          paragraphs: [
            ('Fyll kärlen.', ['SR15:7:41#1']),
          ],
        ),
      ),
      ('nothing found', answerJson(status: 'nothing_found')),
      ('off topic', answerJson(status: 'off_topic')),
      ('structural', answerJson(status: 'refused_structural')),
    ]) {
      test('every answer is stamped: $name', () async {
        final engine = ScriptedEngine(
          toolReplies: [
            searches(['x']),
          ],
          jsonReplies: [json],
        );
        final answer = await analyzerWith(engine)
            .ask(const AskRequest(question: 'Fråga om skyddsrum'));
        expect(answer.libraryVersion, testVersion);
        expect(answer.versionStamp, 'Biblioteksversion 2026.12.0');
      });
    }

    test('passages carry the library version to the model', () async {
      final engine = ScriptedEngine(
        toolReplies: [
          searches(['x']),
        ],
      );
      await analyzerWith(engine).ask(const AskRequest(question: 'Fråga'));
      final user =
          (engine.jsonTurns.single.messages.single as UserMessage).text;
      expect(user, contains('[SR15:7:41#1]'));
      final r = (engine.toolTurns[1].messages[2] as ToolResultsMessage)
          .results
          .single;
      for (final p in r.response['passages'] as List) {
        expect((p as Map)['libraryVersion'], testVersion);
      }
    });
  });
}
