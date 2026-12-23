/// The one real answer from Gemma on a phone, copied from the screen
/// (`test/agent/fixtures/answer_eval_gemma_sample.json`).
library;

import 'dart:convert';
import 'dart:io';

import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/library/library.dart';

import 'eval_run.dart';

EvalRecord loadGemmaSample(LibraryRepository library) {
  final j = jsonDecode(
    File(
      'test/agent/fixtures/answer_eval_gemma_sample.json',
    ).readAsStringSync(),
  ) as Map<String, Object?>;
  List<Passage> passages(String sectionId) => [
    for (final c in library.chunksOf(sectionId))
      Passage(
        chunkId: c.id,
        sectionId: sectionId,
        sectionTitle: library.section(sectionId)!.title,
        sourceId: library.section(sectionId)!.sourceId,
        sourceTitle: library.section(sectionId)!.sourceTitle,
        page: c.printedPageStart,
        pageIndex: c.pageStart,
        text: c.text,
        libraryVersion: c.libraryVersion,
      ),
  ];
  final paragraphs = (j['paragraphs']! as List).cast<Map<String, Object?>>();
  final quotes = (j['quotes']! as List).cast<Map<String, Object?>>();
  final ideas = (j['ideas']! as List).cast<String>();
  final answer = AgentAnswer(
    status: AnswerStatus.answered,
    paragraphs: [
      for (final p in paragraphs)
        AnswerParagraph(p['text']! as String, [
          for (final s in p['sections']! as List) ...passages(s as String),
        ]),
    ],
    quotes: [
      for (final q in quotes)
        AnswerQuote(
          q['text']! as String,
          passages(
            (q['chunkId']! as String).split('#').first,
          ).firstWhere((p) => p.chunkId == q['chunkId']),
        ),
    ],
    explanationLabel: AnswerTexts.plainLanguageLabel,
    ideas: ideas,
    notices: const [AnswerTexts.hazardRemoved, AnswerTexts.doorSealStopgap],
    libraryVersion: library.libraryVersion,
  );
  return EvalRecord(
    caseId: j['caseId']! as String,
    engine: j['engine']! as String,
    profile: EvalProfile.onDevice,
    level: ThinkingLevel.snabb,
    toolCalls: const [],
    toolTurns: 0,
    retrieved: const [],
    prompted: const [],
    retrievalKnown: false,
    // The draft itself is unknown: what is left of it after the checks.
    draftJson: jsonEncode({
      'status': 'answered',
      'paragraphs': [
        for (final p in paragraphs)
          {'text': p['text'], 'citations': p['sections']},
      ],
      'quotes': quotes,
      'ideas': ideas,
    }),
    answer: answer,
  );
}
