/// The free part of the eval: no model, no network. A scripted model does
/// two sensible searches through the real agent, library and prompt
/// budget, and the hand-written ideal answers go through the real
/// guardrails and the on-device schema bounds.
library;

import 'dart:convert';

import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/agent/answer_schema.dart';
import 'package:shelter/agent/guardrails.dart';
import 'package:shelter/agent/prompt_budget.dart';
import 'package:shelter/agent/tools.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/library/library.dart';
import 'package:shelter/retrieval/keyword_search.dart';

import '../fakes.dart';
import 'eval_case.dart';
import 'eval_run.dart';
import 'eval_score.dart';

/// How one key fact fares without a model.
class OfflineFact {
  const OfflineFact({
    required this.fact,
    required this.online,
    required this.onDevice,
    required this.byScale,
    required this.idealSurvives,
    required this.byQuestion,
  });

  final EvalFact fact;

  /// After the two scripted searches. [FactStage.notInDraft] means the fact
  /// is in the answer prompt: the model could have used it.
  final FactStage online;
  final FactStage onDevice;

  /// Whether the fact is in the 4 096-token answer prompt per compaction
  /// level, given everything both searches find.
  final List<bool> byScale;

  /// Whether the fact is left when the ideal answer passes the guardrails.
  final bool idealSurvives;

  /// Whether the question itself, unchanged, finds the fact (top 5).
  final bool byQuestion;
}

class OfflineCase {
  const OfflineCase({
    required this.c,
    required this.facts,
    required this.onDeviceSearches,
    required this.onDeviceRetrieved,
    required this.onDevicePrompted,
    required this.longestShown,
    required this.removedIdeal,
    required this.longestIdeal,
  });

  final EvalCase c;
  final List<OfflineFact> facts;

  /// Searches that ran of the two the scripted model asked for.
  final int onDeviceSearches;
  final int onDeviceRetrieved;
  final int onDevicePrompted;

  /// The longest passage text left in the on-device prompt, in characters.
  final int longestShown;
  final List<String> removedIdeal;

  /// The longest ideal paragraph, in characters.
  final int longestIdeal;

  bool get idealFits =>
      longestIdeal <= onDeviceSchemaBounds['/paragraphs/text']! &&
      c.ideal.length <= onDeviceSchemaBounds['/paragraphs']!;
}

ScriptedEngine _twoSearches(EvalCase c) => ScriptedEngine(
  toolReplies: [
    searches([c.query]),
    searches([c.question]),
  ],
);

Future<OfflineCase> offlineCheck(EvalCase c, LibraryRepository library) async {
  Future<EvalRecord> run(EvalProfile p) => runEvalCase(
    c,
    engine: _twoSearches(c),
    engineName: 'skript',
    library: library,
    profile: p,
  );
  final online = await run(EvalProfile.online);
  final phone = await run(EvalProfile.onDevice);

  final request = AskRequest(
    question: c.question,
    history: c.history,
    mode: AnalyzerMode.offline,
  );
  // Everything both searches find, best first as the agent ranks it.
  final both = RetrievalLedger();
  for (final query in [c.query, c.question]) {
    await SearchLibraryTool(
      KeywordSearch(library),
      RepositorySectionSource(library),
    ).run({'query': query}, both);
  }
  final fits = [
    for (final scale in AgentAnalyzer.compactionScales)
      promptedPassages(
        PromptBudget(
          evalOnDeviceContext,
          contentScale: scale,
        ).fitAnswer(request, both.ranked, '').message,
      ),
  ];

  final asked = RetrievalLedger();
  await SearchLibraryTool(
    KeywordSearch(library),
    RepositorySectionSource(library),
  ).run({'query': c.question}, asked);

  final ledger = RetrievalLedger();
  final repo = RepositorySectionSource(library);
  for (final id in {for (final p in c.ideal) ...p.citations}) {
    await GetSectionTool(repo).run({'id': id}, ledger);
  }
  final ideal = evalFinalizer(library.libraryVersion).finalize(
    DraftAnswer.parse(
      jsonEncode({
        'status': 'answered',
        'paragraphs': [
          for (final p in c.ideal) {'text': p.text, 'citations': p.citations},
        ],
      }),
    ),
    ledger,
    question: c.question,
  );
  final kept = [for (final p in ideal.paragraphs) p.text];

  return OfflineCase(
    c: c,
    facts: [
      for (final f in c.facts)
        OfflineFact(
          fact: f,
          online: retrievalStage(c, f, online.retrieved, online.prompted),
          onDevice: retrievalStage(c, f, phone.retrieved, phone.prompted),
          byScale: [
            for (final p in fits)
              retrievalStage(c, f, const [], p) == FactStage.notInDraft,
          ],
          idealSurvives: kept.any(f.isIn),
          byQuestion:
              retrievalStage(c, f, asked.passages, const []) !=
              FactStage.neverRetrieved,
        ),
    ],
    onDeviceSearches: phone.toolCalls.length,
    onDeviceRetrieved: phone.retrieved.length,
    onDevicePrompted: phone.prompted.length,
    longestShown: phone.prompted.fold(
      0,
      (n, p) => p.text.length > n ? p.text.length : n,
    ),
    removedIdeal: [
      for (final p in c.ideal)
        for (final s in Guardrails.sentences(p.text))
          if (!kept.any((k) => k.contains(s))) s,
    ],
    longestIdeal: c.ideal.fold(
      0,
      (n, p) => p.text.length > n ? p.text.length : n,
    ),
  );
}

String offlineReport(List<OfflineCase> all) {
  final facts = [for (final x in all) ...x.facts];
  int count(bool Function(OfflineFact) test) => facts.where(test).length;
  final b = StringBuffer()
    ..writeln('# Gratiskontroll utan modell\n')
    ..writeln(
      '${all.length} frågor, ${facts.length} nyckelfakta. Två sökningar per '
      'fråga: fixturens sökord och sedan frågan själv.\n',
    )
    ..writeln('| Nyckelfakta | Online | På telefonen |\n|---|---|---|');
  for (final (stage, label) in const [
    (FactStage.notInDraft, 'I svarsprompten'),
    (FactStage.cutByFitting, 'Hämtade men bortskurna'),
    (FactStage.neverRetrieved, 'Hämtades aldrig'),
  ]) {
    b.writeln(
      '| $label | ${count((f) => f.online == stage)} '
      '| ${count((f) => f.onDevice == stage)} |',
    );
  }
  b.writeln(
    '\nFrågan själv som sökning (topp 5) hittar '
    '${count((f) => f.byQuestion)} av ${facts.length} fakta.',
  );
  b.writeln('\nAlla träffar från båda sökningarna i 4 096 token:\n');
  for (final (i, scale) in AgentAnalyzer.compactionScales.indexed) {
    b.writeln(
      '- nivå $i ($scale): ${count((f) => f.byScale[i])} av ${facts.length} '
      'fakta i prompten',
    );
  }
  final max = onDeviceSchemaBounds['/paragraphs/text'];
  b
    ..writeln(
      '\nIdealsvar som ryms i telefonschemat ($max tecken per stycke): '
      '${all.where((x) => x.idealFits).length} av ${all.length}.',
    )
    ..writeln(
      'Fakta i idealsvaren som kontrollerna tar bort: '
      '${count((f) => !f.idealSurvives)} av ${facts.length}.\n',
    )
    ..writeln(
      '| Fråga | Frågan själv hittar | Online i prompten | Telefon i prompten | Sökningar | '
      'Hämtade/visade | Längsta avsnitt | Nivå 0/1/2 | Idealsvar |\n'
      '|---|---|---|---|---|---|---|---|---|',
    );
  for (final x in all) {
    String share(bool Function(OfflineFact) t) =>
        '${x.facts.where(t).length}/${x.facts.length}';
    b.writeln(
      '| ${x.c.id} | ${share((f) => f.byQuestion)} '
      '| ${share((f) => f.online == FactStage.notInDraft)} '
      '| ${share((f) => f.onDevice == FactStage.notInDraft)} '
      '| ${x.onDeviceSearches} | ${x.onDeviceRetrieved}/${x.onDevicePrompted} '
      '| ${x.longestShown} '
      '| ${[for (var i = 0; i < 3; i++) share((f) => f.byScale[i])].join(' ')} '
      '| ${x.longestIdeal} tecken, ${share((f) => f.idealSurvives)} kvar |',
    );
  }
  b.writeln();
  for (final x in all) {
    for (final f in x.facts) {
      if (f.onDevice != FactStage.notInDraft) {
        b.writeln(
          '- ${x.c.id}, ”${f.fact.label}”: telefonen ${f.onDevice.label}'
          '${f.online == f.onDevice ? ' (online också)' : ''}',
        );
      }
    }
    for (final s in x.removedIdeal) {
      b.writeln('- ${x.c.id}, borttaget ur idealsvaret: ”$s”');
    }
  }
  return b.toString();
}
