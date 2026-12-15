import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/agent/tools.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/library/library.dart';
import 'package:shelter/retrieval/keyword_search.dart';

import 'fakes.dart';

/// Issue #6 done-when: 10 test questions get correct references. Runs
/// them through the real bundled library and `KeywordSearch`, with a fake
/// model that searches with the fixture's query and cites the top hit.
/// The live run with Gemini is `test/ai/gemini_live_test.dart`.
void main() {
  late LibraryRepository repo;
  final questions = (jsonDecode(
    File('test/agent/fixtures/test_questions.json').readAsStringSync(),
  ) as List).cast<Map<String, Object?>>();

  setUpAll(
    () => repo = LibraryRepository.openFile('assets/library/library.sqlite'),
  );
  tearDownAll(() => repo.close());

  test('there are 10 questions, each naming an existing section', () {
    expect(questions, hasLength(10));
    for (final q in questions) {
      expect(
        repo.exists(q['expectedSectionId'] as String),
        isTrue,
        reason: '${q['expectedSectionId']}',
      );
    }
  });

  for (final (i, q) in questions.indexed) {
    final question = q['question'] as String;
    final expected = q['expectedSectionId'] as String;
    test('${i + 1}. $question → $expected', () async {
      final engine = ScriptedEngine(
        toolReplies: [
          searches([q['query'] as String]),
        ],
        onJsonTurn: (c) {
          // Cite the top hit: the first passage in the answer message.
          final text = (c.messages.single as UserMessage).text;
          final top = RegExp(
            r'^\[([^\]]+#\d+)\]',
            multiLine: true,
          ).firstMatch(text)!.group(1)!;
          return answerJson(
            paragraphs: [
              ('Enligt källan gäller detta.', [top]),
            ],
          );
        },
      );
      final analyzer = AgentAnalyzer(
        engine: engine,
        retriever: KeywordSearch(repo),
        sections: RepositorySectionSource(repo),
        libraryVersion: repo.libraryVersion,
      );
      final answer = await analyzer.ask(AskRequest(question: question));
      expect(answer.status, AnswerStatus.answered);
      expect(answer.sources.map((p) => p.sectionId), contains(expected));
      expect(answer.libraryVersion, repo.libraryVersion);
      final source = answer.sources.first;
      expect(source.libraryVersion, repo.libraryVersion);
      expect(source.sourceTitle, repo.source(source.sourceId)!.title);
    });
  }
}
