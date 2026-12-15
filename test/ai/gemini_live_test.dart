// Opt-in live run of the 10 test questions with Gemini (Issue #6).
// Skipped unless a key is given at build time:
//   flutter test --dart-define-from-file=config/secrets.json test/ai/gemini_live_test.dart
// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/gemini/gemini_analyzer.dart';
import 'package:shelter/ai/gemini/gemini_config.dart';
import 'package:shelter/library/library.dart';
import 'package:shelter/retrieval/keyword_search.dart';

void main() {
  test(
    '10 test questions get the expected reference (live Gemini)',
    () async {
      final repo = LibraryRepository.openFile('assets/library/library.sqlite');
      addTearDown(repo.close);
      final analyzer = GeminiAnalyzer(
        library: repo,
        retriever: KeywordSearch(repo),
      );
      final questions = (jsonDecode(
        File('test/agent/fixtures/test_questions.json').readAsStringSync(),
      ) as List).cast<Map<String, Object?>>();

      var correct = 0;
      for (final (i, q) in questions.indexed) {
        final expected = q['expectedSectionId'] as String;
        String line;
        try {
          final answer = await analyzer.ask(
            AskRequest(question: q['question'] as String),
          );
          final cited = answer.sources.map((p) => p.sectionId).toSet();
          final ok = cited.contains(expected);
          if (ok) correct++;
          expect(answer.libraryVersion, repo.libraryVersion);
          line =
              '${ok ? 'OK  ' : 'MISS'} ${answer.status.name}, '
              '${answer.searchesUsed} sökn., källor: ${cited.join(', ')}';
        } on AiException catch (e) {
          line = 'FEL  ${e.kind.name}: ${e.message}';
        }
        print('${i + 1}. $expected\n   $line');
        // The free quota answers HTTP 429 when questions run back to back.
        if (i < questions.length - 1) {
          await Future<void>.delayed(const Duration(seconds: 12));
        }
      }
      print('Rätt referens: $correct av ${questions.length}');
      expect(correct, questions.length);
    },
    skip: GeminiConfig.apiKey.isEmpty
        ? 'Ingen GEMINI_API_KEY (--dart-define-from-file=config/secrets.json)'
        : false,
    timeout: const Timeout(Duration(minutes: 25)),
  );
}
