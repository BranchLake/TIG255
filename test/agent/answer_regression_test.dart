import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/agent/tools.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/library/library.dart';
import 'package:shelter/retrieval/keyword_search.dart';

import 'fakes.dart';

/// Regression: "every answer says it can't answer, even though the
/// documents have the answer". The 10 fixture questions run through the
/// real library, `KeywordSearch` and the whole answer pipeline. The fake
/// model answers the way real models did when the bug showed:
///
/// - it labels the answer `nothing_found` because the passages answer only
///   part of a broad question, although it cites them;
/// - it copies the ids as the answer message shows them, `[id]`;
/// - it writes sentences with words like "hållas" and "kapacitet", which
///   the structural guardrail used to read as "hål" and "kapa";
/// - it adds a general, uncited paragraph.
///
/// Each one used to end in "Hittade inget i källorna". Now the cited part
/// is an answer and the uncited part is a marked own thought.
void main() {
  late LibraryRepository repo;
  final questions = (jsonDecode(
    File('test/agent/fixtures/test_questions.json').readAsStringSync(),
  ) as List).cast<Map<String, Object?>>();

  setUpAll(
    () => repo = LibraryRepository.openFile('assets/library/library.sqlite'),
  );
  tearDownAll(() => repo.close());

  for (final (i, q) in questions.indexed) {
    final question = q['question'] as String;
    final expected = q['expectedSectionId'] as String;
    test('${i + 1}. $question gets a cited answer ($expected)', () async {
      final engine = ScriptedEngine(
        toolReplies: [
          searches([q['query'] as String]),
          const ModelMessage(text: 'Jag hittade relevanta avsnitt.'),
        ],
        onJsonTurn: (c) {
          final text = (c.messages.single as UserMessage).text;
          final ids = [
            for (final m in RegExp(
              r'^\[([^\]]+#\d+)\]',
              multiLine: true,
            ).allMatches(text))
              m.group(1)!,
          ];
          return jsonEncode({
            'paragraphs': [
              {
                'text':
                    'Enligt avsnittet ska detta hållas i ordning och ha '
                    'tillräcklig kapacitet.',
                'citations': ['[${ids.first}]'],
              },
              {
                'text': 'Det kan vara bra att göra en checklista.',
                'citations': <String>[],
              },
            ],
            'status': 'nothing_found',
          });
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
      expect(answer.text, isNot(startsWith('Hittade inget i källorna')));
      expect(answer.sources.map((p) => p.sectionId), contains(expected));
      expect(
        answer.paragraphs.first.text,
        contains('hållas i ordning och ha tillräcklig kapacitet'),
      );
      expect(answer.ownThoughts, ['Det kan vara bra att göra en checklista.']);
      expect(answer.libraryVersion, repo.libraryVersion);
    });
  }
}
