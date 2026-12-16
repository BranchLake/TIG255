// Opt-in live check of Groq with one real question. One question, so it
// spends only a few of the free tier's daily requests. Skipped unless a
// key is given at build time:
//   flutter test --dart-define-from-file=config/secrets.json test/ai/groq_live_test.dart
// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/agent/tools.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/groq/groq_config.dart';
import 'package:shelter/ai/groq/groq_engine.dart';
import 'package:shelter/library/library.dart';
import 'package:shelter/retrieval/keyword_search.dart';

void main() {
  test(
    'one test question gets the expected reference (live Groq)',
    () async {
      final repo = LibraryRepository.openFile('assets/library/library.sqlite');
      addTearDown(repo.close);
      final analyzer = AgentAnalyzer(
        engine: GroqEngine(),
        retriever: KeywordSearch(repo),
        sections: RepositorySectionSource(repo),
        libraryVersion: repo.libraryVersion,
      );
      final q = (jsonDecode(
        File('test/agent/fixtures/test_questions.json').readAsStringSync(),
      ) as List).cast<Map<String, Object?>>().first;
      final expected = q['expectedSectionId'] as String;

      final watch = Stopwatch()..start();
      final answer = await analyzer.ask(
        AskRequest(question: q['question'] as String),
      );
      final cited = answer.sources.map((p) => p.sectionId).toSet();
      print(
        '${answer.status.name} in ${watch.elapsed.inSeconds} s, '
        '${answer.searchesUsed} sökn., källor: ${cited.join(', ')}',
      );
      for (final p in answer.paragraphs) {
        print('  ${p.text}');
      }
      expect(cited, contains(expected));
    },
    skip: GroqConfig.apiKey.isEmpty
        ? 'Ingen GROQ_API_KEY (--dart-define-from-file=config/secrets.json)'
        : false,
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
