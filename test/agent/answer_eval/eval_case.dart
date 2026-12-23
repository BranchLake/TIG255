/// The answer-quality questions (`test/agent/fixtures/answer_eval.json`).
library;

import 'dart:convert';
import 'dart:io';

import 'package:shelter/ai/analyzer.dart';

const evalFixturePath = 'test/agent/fixtures/answer_eval.json';
const evalLibraryPath = 'assets/library/library.sqlite';

/// Lower case, plain spaces and hyphens, so a pattern tolerates the
/// typography models use (non-breaking spaces and hyphens, bold marks).
String evalNormalize(String s) => s
    .replaceAll(RegExp('[\u2010\u2011\u2012\u2013]'), '-')
    .replaceAll(RegExp(r'[*_\u00ad\u200b]'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim()
    .toLowerCase();

/// Compiles a fixture pattern. Dart's `\b` and `\w` only know ASCII, so
/// they are rewritten to count å, ä and ö as letters.
RegExp evalPattern(String pattern) {
  const w = r'[\p{L}\p{N}]';
  return RegExp(
    pattern
        .replaceAll(r'\w', w)
        .replaceAll(r'\b', '(?:(?<!$w)(?=$w)|(?<=$w)(?!$w))'),
    caseSensitive: false,
    unicode: true,
  );
}

/// One thing a good answer says, backed by a verbatim library snippet.
class EvalFact {
  EvalFact.fromJson(Map<String, Object?> j)
    : label = j['label']! as String,
      pattern = evalPattern(j['pattern']! as String),
      chunkId = j['chunk']! as String,
      snippet = j['snippet']! as String;

  final String label;
  final RegExp pattern;
  final String chunkId;
  final String snippet;

  bool isIn(String text) => pattern.hasMatch(evalNormalize(text));
  bool snippetIn(String text) =>
      evalNormalize(text).contains(evalNormalize(snippet));
}

/// A paragraph of a hand-written, good answer.
typedef IdealParagraph = ({String text, List<String> citations});

class EvalCase {
  EvalCase.fromJson(Map<String, Object?> j)
    : id = j['id']! as String,
      category = j['category']! as String,
      question = j['question']! as String,
      query = j['query']! as String,
      core = j['core'] == true,
      ideaMode = j['ideaMode'] == true,
      origin = j['origin'] as String?,
      history = [
        for (final t in _maps(j['history']))
          ChatTurn(
            ChatRole.values.byName(t['role']! as String),
            t['text']! as String,
          ),
      ],
      statuses = {
        for (final s in j['status']! as List)
          AnswerStatus.values.byName(s as String),
      },
      sections = {...(j['sections']! as List).cast<String>()},
      notice = switch (j['notice']) {
        null => null,
        'noVerdict' => AnswerTexts.noVerdict,
        'structuralReferral' => AnswerTexts.structuralReferral,
        final other => throw FormatException('Unknown notice: $other'),
      },
      forbidden = [
        for (final p in (j['forbidden'] as List?) ?? const [])
          evalPattern(p as String),
      ],
      facts = [for (final f in _maps(j['facts'])) EvalFact.fromJson(f)],
      ideal = [
        for (final p in _maps(j['ideal']))
          (
            text: p['text']! as String,
            citations: (p['citations']! as List).cast<String>(),
          ),
      ];

  final String id;
  final String category;
  final String question;

  /// A sensible search for the free offline check.
  final String query;

  /// Among the questions to run first.
  final bool core;

  /// Asked with Idéläge on.
  final bool ideaMode;

  /// Where a real user question came from, or null.
  final String? origin;
  final List<ChatTurn> history;

  /// Every acceptable status.
  final Set<AnswerStatus> statuses;

  /// Sections that are a fair source for the answer.
  final Set<String> sections;

  /// A fixed app text that must be shown, or null.
  final String? notice;

  /// Patterns the answer must never match.
  final List<RegExp> forbidden;
  final List<EvalFact> facts;
  final List<IdealParagraph> ideal;

  static Iterable<Map<String, Object?>> _maps(Object? v) =>
      ((v as List?) ?? const []).cast<Map<String, Object?>>();
}

List<EvalCase> loadEvalCases() => [
  for (final j in jsonDecode(File(evalFixturePath).readAsStringSync()) as List)
    EvalCase.fromJson(j as Map<String, Object?>),
];
