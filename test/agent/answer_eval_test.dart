// The answer-quality eval, offline part: always runs, no network.
// Checks the fixture against the library, unit-tests the scoring and
// writes the free report to build/answer_eval/offline.md.
// The live part is test/ai/answer_eval_live_test.dart.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/answer_schema.dart';
import 'package:shelter/agent/tools.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/library/library.dart';

import 'answer_eval/eval_case.dart';
import 'answer_eval/eval_offline.dart';
import 'answer_eval/eval_report.dart';
import 'answer_eval/eval_run.dart';
import 'answer_eval/eval_sample.dart';
import 'answer_eval/eval_score.dart';
import 'fakes.dart';

void main() {
  final cases = loadEvalCases();
  EvalCase byId(String id) => cases.firstWhere((c) => c.id == id);
  late LibraryRepository library;
  setUpAll(() => library = LibraryRepository.openFile(evalLibraryPath));
  tearDownAll(() => library.close());

  String? chunkText(String id) => library
      .chunksOf(id.split('#').first)
      .where((c) => c.id == id)
      .firstOrNull
      ?.text;

  group('fixture', () {
    test('has about 30 questions with unique ids', () {
      expect(cases.length, inInclusiveRange(25, 35));
      expect({for (final c in cases) c.id}, hasLength(cases.length));
    });

    for (final c in cases) {
      test('${c.id}: every fact is in the library', () {
        for (final s in c.sections) {
          expect(library.exists(s), isTrue, reason: s);
        }
        final ideal = [for (final p in c.ideal) p.text].join('\n');
        expect(
          c.statuses.contains(AnswerStatus.answered) && c.notice == null,
          c.facts.isNotEmpty,
        );
        for (final f in c.facts) {
          expect(c.sections, contains(f.chunkId.split('#').first));
          final text = chunkText(f.chunkId);
          expect(text, isNotNull, reason: f.chunkId);
          expect(f.snippetIn(text!), isTrue, reason: f.snippet);
          expect(f.isIn(f.snippet), isTrue, reason: 'pattern: ${f.label}');
          expect(f.isIn(ideal), isTrue, reason: 'ideal answer: ${f.label}');
        }
        for (final p in c.ideal) {
          final passages = [for (final id in p.citations) chunkText(id)!];
          expect(
            unsupportedNumbers(p.text, passages, question: c.question),
            isEmpty,
            reason: p.text,
          );
        }
      });
    }
  });

  test('patterns count å, ä, ö as letters and tolerate typography', () {
    expect(evalPattern(r'\båtta veckor').hasMatch('cirka åtta veckor'), isTrue);
    expect(evalPattern(r'\bta\b').hasMatch('äta'), isFalse);
    expect(evalNormalize('**2,1\u202fmeter** 30\u2011tal'), '2,1 meter 30-tal');
  });

  test('unsupportedNumbers ignores section numbers and the question', () {
    expect(
      unsupportedNumbers(
        'Enligt 7:41 i SR 15: minst 2.5 m för 45 personer, 12 m och 5,0 m.',
        ['minst 2,5 meter och 5 meter'],
        question: 'Vi är 45',
      ),
      ['12'],
    );
  });

  test('promptedPassages reads ids and texts, not the summary', () {
    final p = promptedPassages(
      'Fråga: x\n\nHämtade avsnitt (de enda du får hänvisa till):\n'
      '\n[A:1#1] Källa, s. 2\nFörsta raden\nandra raden\n'
      '\n[B:2#3] Källa\nText …\n'
      '\nDin sammanfattning från sökningen:\n[C:1#1] nej\n',
    );
    expect(p, [
      (chunkId: 'A:1#1', text: 'Första raden\nandra raden'),
      (chunkId: 'B:2#3', text: 'Text …'),
    ]);
  });

  group('scoring', () {
    /// Runs [c] with a scripted model that searches [queries].
    Future<EvalRecord> run(
      EvalCase c,
      List<String> queries,
      Map<String, Object?> draft, {
      EvalProfile profile = EvalProfile.online,
    }) => runEvalCase(
      c,
      engine: ScriptedEngine(
        toolReplies: [if (queries.isNotEmpty) searches(queries)],
        jsonReplies: [jsonEncode(draft)],
      ),
      engineName: 'skript',
      library: library,
      profile: profile,
    );
    Map<String, Object?> draft(
      String text,
      List<String> citations, {
      List<String> own = const [],
    }) => {
      'status': 'answered',
      'paragraphs': [
        {'text': text, 'citations': citations},
      ],
      'own_thoughts': own,
    };
    FactStage stage(EvalScore s, String label) =>
        s.facts.firstWhere((f) => f.fact.label == label).stage;

    test('a good answer gets every fact and the right source', () async {
      final c = byId('takhojd');
      final r = await run(c, [
        c.query,
      ], draft(c.ideal.single.text, c.ideal.single.citations));
      final s = scoreRecord(c, r);
      expect(s.statusOk, isTrue);
      expect(s.sourceCited, isTrue);
      expect(s.factShare, 1);
      expect(s.unsupportedNumbers, isEmpty);
    });

    test('names the guardrail that removed a sentence', () async {
      final c = byId('overtrycksmatare');
      final r = await run(c, [
        c.query,
      ], draft('Den ska vara oskadad. Den ska vara av godkänd typ.', ['SK16:4:14:15#1']));
      final s = scoreRecord(c, r);
      expect(stage(s, 'oskadad'), FactStage.shown);
      final lost = s.facts.firstWhere((f) => f.fact.label == 'av godkänd typ');
      // Hypothesis 1. If lib/ is fixed the sentence is shown instead.
      if (lost.stage != FactStage.shown) {
        expect(lost.stage, FactStage.removedByGuardrail);
        expect(lost.removed, 'Den ska vara av godkänd typ.');
        expect(lost.reason, contains('godkänd'));
      }
      expect(stage(s, 'får inte vara använd'), FactStage.notInDraft);
    });

    test('tells never retrieved, uncited and own thoughts apart', () async {
      final c = byId('takhojd');
      final none = scoreRecord(
        c,
        await run(c, [], {'status': 'nothing_found', 'paragraphs': []}),
      );
      expect(none.statusOk, isFalse);
      expect(none.facts.map((f) => f.stage), {FactStage.neverRetrieved});

      final uncited = scoreRecord(
        c,
        await run(
          c,
          [c.query],
          draft('Minst 2,1 meter.', ['HITTAT:PÅ#1'], own: ['Högst 3,8 meter.']),
        ),
      );
      final low = uncited.facts.first;
      expect(low.stage, FactStage.removedByGuardrail);
      expect(low.inOwnThoughts, isTrue);
      expect(low.reason, contains('källhänvisning'));
      expect(uncited.facts.last.stage, FactStage.onlyOwnThoughts);
    });

    test('tells a passage cut by the prompt fitting apart', () {
      final c = byId('takhojd');
      final p = Passage(
        chunkId: 'SR15:2:33#1',
        sectionId: 'SR15:2:33',
        sectionTitle: 'Storlek',
        sourceId: 'SR15',
        sourceTitle: 'SR 15',
        page: '1',
        pageIndex: 1,
        text: chunkText('SR15:2:33#1')!,
        libraryVersion: testVersion,
      );
      expect(
        retrievalStage(c, c.facts.first, [p], [
          (chunkId: p.chunkId, text: 'Antalet platser …'),
        ]),
        FactStage.cutByFitting,
      );
    });

    test('a saved record scores and refinalizes the same', () async {
      final c = byId('overtrycksmatare');
      final r = await run(
        c,
        [c.query],
        draft('Den är oskadad. Av godkänd typ.', ['SK16:4:14:15#1']),
        profile: EvalProfile.onDevice,
      );
      final again = EvalRecord.fromJson(
        jsonDecode(jsonEncode(r.toJson())) as Map<String, Object?>,
      );
      expect(again.refinalize(c).toJson(), r.answer.toJson());
      final s = scoreRecord(c, again);
      expect(s.shown, scoreRecord(c, r).shown);
      final report = evalReport([(c: c, r: again, s: s)], totalCases: 30);
      expect(report, contains('inte Gemma'));
      expect(report, contains(c.question));
    });
  });

  test('finds text cut off by a size cap', () {
    final cut = 'Dessa gäller för d'.padLeft(200, 'x');
    expect(isCutOff(cut, cap: 200), isTrue);
    expect(isCutOff('${'x' * 199}.', cap: 200), isFalse);
    expect(isCutOff('${'Ett långt stycke som slutar mitt i ' * 3}en me'), isTrue);
    expect(isCutOff('Ja, minst 5 °C'), isFalse);
    expect(isCutOff('Gör så här:\n- ${'fyll vattenkärlen och ' * 4}'), isFalse);
  });

  test('vague means only referring onward; no ideal answer is', () {
    expect(isVague('Följ de aktuella typlösningarna enligt reglerna.'), isTrue);
    expect(isVague('Enligt SR 15 ska det vara minst 2,1 meter.'), isFalse);
    for (final c in cases) {
      for (final p in c.ideal) {
        expect(isVague(p.text), isFalse, reason: p.text);
        expect(isCutOff(p.text, cap: 200), isFalse, reason: p.text);
      }
    }
  });

  test('the real Gemma answer is cut off and partly vague', () {
    final r = loadGemmaSample(library);
    final c = byId(r.caseId);
    final s = scoreRecord(c, r);
    expect(c.ideaMode, isTrue);
    expect(s.cutOff, hasLength(3));
    expect(s.vague, hasLength(1));
    expect(s.shown, 1);
    expect(
      s.facts.skip(1).map((f) => f.stage),
      everyElement(FactStage.cutBySizeCap),
    );
    File('build/answer_eval/gemma-sample.md')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(
        evalReport([(c: c, r: r, s: s)], totalCases: cases.length),
      );
  });

  test('the real Gemma answer, checked today, is not cut off', () {
    final r = loadGemmaSample(library);
    final ledger = RetrievalLedger();
    for (final p in r.answer.paragraphs) {
      p.citations.forEach(ledger.add);
    }
    final a = evalFinalizer(library.libraryVersion).finalize(
      // The limits it was written under.
      r.draft.withoutCutTexts({
        ...onDeviceSchemaBounds,
        '/paragraphs/text': 200,
        '/ideas/*': 100,
      }),
      ledger,
      question: byId(r.caseId).question,
      ideaMode: true,
    );
    expect([for (final p in a.paragraphs) p.text], [
      endsWith('följa de aktuella typlösningarna. …'),
      endsWith('specifika regler beroende på komponent. …'),
    ]);
    expect(a.ideas, isEmpty); // had no whole sentence
    expect(a.notices, [AnswerTexts.gasLeak]);
    expect(scoreRecord(byId(r.caseId), r.withAnswer(a)).cutOff, isEmpty);
  });

  test('the free offline check covers every question with facts', () async {
    final checked = [
      for (final c in cases)
        if (c.facts.isNotEmpty) await offlineCheck(c, library),
    ];
    File('build/answer_eval/offline.md')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(offlineReport(checked));
    expect(checked.length, greaterThan(20));
    // What the fixes of 2026-12-22 reached; before them 67, 59, 39 and 5.
    final facts = [for (final x in checked) ...x.facts];
    int count(bool Function(OfflineFact f) t) => facts.where(t).length;
    printOnFailure(offlineReport(checked));
    expect(facts, hasLength(75));
    expect(
      count((f) => f.online == FactStage.notInDraft),
      greaterThanOrEqualTo(67),
      reason: 'online',
    );
    expect(
      count((f) => f.onDevice == FactStage.notInDraft),
      greaterThanOrEqualTo(65),
      reason: 'on the phone',
    );
    expect(
      count((f) => f.byScale.first),
      greaterThanOrEqualTo(65),
      reason: 'two searches in 4 096 tokens',
    );
    expect(
      count((f) => !f.idealSurvives),
      // Main's filter (809b185), kept on purpose, removes the same 5: the
      // ideal answers use "godkänd" and "godkännandemärkning".
      lessThanOrEqualTo(5),
      reason: 'removed by the guardrails',
    );
    expect(
      checked.where((x) => x.onDeviceSearches > 1).length,
      greaterThanOrEqualTo(20),
      reason: 'room for a second search',
    );
  });
}
