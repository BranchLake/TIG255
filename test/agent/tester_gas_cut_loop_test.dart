// Tester: gas phrasings, cut-off texts and the end of the search loop.
import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/agent/answer_schema.dart';
import 'package:shelter/agent/cut_text.dart';
import 'package:shelter/agent/guardrails.dart';
import 'package:shelter/ai/analyzer.dart';

import 'fakes.dart';

void main() {
  group('gas: notice', () {
    for (final q in [
      'det luktar gas',
      'Luktar gas här inne, vad gör jag?',
      'DET LUKTAR GAS',
      'Vi känner gaslukt',
      'Det luktar starkt av gas i trapphuset',
      'gas läcker ut från spisen',
      'Gasflaskan läcker',
      'gasläckage i källaren',
      'Hur stoppar jag en gas läcka?',
      'Läckande gasledning, vad gör vi?',
      'Det läcker ut gas',
      'Det luktar gasol',
      'Det pyser gas från ledningen',
      'Det doftar gas',
      'Det luktar som gas i skyddsrummet',
      'Kan det vara gas som luktar?',
      'Lukten av gas är stark',
      'Vi har en läcka på gasröret',
      'det luktar ruttna ägg från gasspisen',
      'gasen läcker',
      'Vad gör jag vid gasutsläpp?',
      'känner lukten av gas',
    ]) {
      test(q, () => expect(Guardrails.asksGasLeak(q), isTrue));
    }
  });
  group('gas: no notice', () {
    for (final q in [
      'Hur tätar jag en gastät dörr som läcker?',
      'Gasmasken luktar gummi',
      'Gasfiltret läcker damm',
      'Luktar gasmasker illa?',
      'Hur länge räcker gasfiltret?',
      'Det luktar mögel',
      'Läcker gastätningen?',
      'Hur skyddar skyddsrummet mot gas?',
    ]) {
      test(q, () => expect(Guardrails.asksGasLeak(q), isFalse));
    }
  });

  group('cut', () {
    String? cut(String t, {bool keep = true}) =>
        CutText.finish(t, t.runes.length, keepStart: keep);
    const cases = {
      'Fyll kärlen. Använd t.ex. en sla': 'Fyll kärlen. …',
      'Fyll kärlen. Höjden är ca 2,5 m och bredd': 'Fyll kärlen. …',
      'Fyll kärlen. Se s. 95 i handbo': 'Fyll kärlen. …',
      'Fyll kärlen. Höjden är 2,': 'Fyll kärlen. …',
      // "m." after a number and before a capital ends the sentence.
      'Höjden är 2,5 m. Bredden är ca. 3 m och': 'Höjden är 2,5 m. …',
      'Fyll kärlen. Lyft med bl.a.': 'Fyll kärlen. …',
      'Fyll kärlen. Ta bort locket. Men aldrig när flä':
          'Fyll kärlen. Ta bort locket. Men aldrig när …',
    };
    cases.forEach((i, o) => test(i, () => expect(cut(i), o)));

    // The rest is a warning in other words: it may not vanish silently.
    for (final s in [
      'Öppna ventilen. Gör det först när larmet har upphö',
      'Öppna ventilen. Stäng av strömmen innan du bör',
      'Starta aggregatet. Endast utomhus får de',
      'Öppna dörren. Såvida inte larmet lju',
      'Öppna dörren. Det kan vara livsfarligt att gå u',
      'Öppna dörren. Vänta tills larmet har slut',
      'Öppna dörren. Detta är förbjudet när det brin',
      'Öppna dörren. Ingen får dock vista',
      'Öppna dörren. Ingen får vistas i slus',
      'Öppna dörren. Se till att fläkten är avstän',
      'Drick vattnet. Koka det i så fall för',
      'Öppna ventilen. Tänk på att gasen är gif',
    ]) {
      test('warning: $s', () => expect(cut(s), endsWith(' …')));
    }
    for (final s in ['Ja, minst 5 °C', 'Fyll kärlen', 'Höjden är 2,5 m']) {
      test('complete: $s', () => expect(CutText.finish(s, 410, keepStart: true), s));
    }
  });

  test('cut anywhere, a paragraph never ends mid-word or mid-sentence', () async {
    const id = 'MCF0197:iordningstallande:vattenkarl#1';
    final cap = onDeviceSchemaBounds['/paragraphs/text']!;
    final long =
        'Fyll kärlen med t.ex. en slang. Höjden är 2,5 m enligt s. 95. '
                'Ställ dem på golvet intill väggen och låt dem stå. ' *
            8;
    final bad = <String>[];
    for (var from = 0; from < 110; from++) {
      final text = long.substring(from, from + cap);
      final a = await AgentAnalyzer(
        engine: ScriptedEngine(
          toolReplies: [
            searches(['kärl']),
          ],
          jsonReplies: [
            answerJson(
              paragraphs: [
                (text, [id]),
              ],
            ),
          ],
        ),
        retriever: FakeRetriever(defaultHits),
        sections: FakeSections({}),
        libraryVersion: testVersion,
        maxRounds: AgentAnalyzer.onDeviceMaxRounds,
        contextTokens: () => 4096,
      ).ask(const AskRequest(question: 'Vatten?'));
      final shown = a.paragraphs.single.text;
      final ok = ['slang.', 's. 95.', 'stå.', ' …'].any(shown.endsWith);
      if (!ok) bad.add('$from: …${shown.substring(shown.length - 30)}');
    }
    expect(bad, isEmpty);
  });

  group('the loop ends, Snabb on the phone', () {
    Future<(ScriptedEngine, AgentAnswer)> run(
      ModelMessage Function(EngineConversation, int) turn, {
      int context = 4096,
    }) async {
      final e = ScriptedEngine(
        onToolTurn: turn,
        onJsonTurn: (_) => answerJson(status: 'nothing_found'),
      );
      final a = await AgentAnalyzer(
        engine: e,
        retriever: FakeRetriever(defaultHits),
        sections: FakeSections({
          'SR15:9:9': ['Hela.'],
        }),
        libraryVersion: testVersion,
        maxRounds: AgentAnalyzer.onDeviceMaxRounds,
        contextTokens: () => context,
      ).ask(const AskRequest(question: 'Vatten?', mode: AnalyzerMode.offline));
      return (e, a);
    }

    int calls(ScriptedEngine e) => e.toolTurns.length + e.jsonTurns.length;
    ModelMessage call(String name, Map<String, Object?> args) =>
        ModelMessage(toolCalls: [ToolCall(name: name, args: args)]);

    final endless = {
      'searches': (_, int i) => searches(['q$i']),
      'many searches at once': (_, int i) => searches(['a', 'b', 'c', 'd']),
      'sections': (_, int i) => call('get_section', {'id': 'SR15:9:9'}),
      'unknown section': (_, int i) => call('get_section', {'id': 'NIX'}),
      'unknown tool': (_, int i) => call('nix', {}),
      'empty query': (_, int i) => searches(['']),
    };
    endless.forEach((name, turn) {
      test('endless $name', () async {
        for (final ctx in [2048, 4096, 8192]) {
          final (e, a) = await run(turn, context: ctx);
          expect(calls(e), lessThanOrEqualTo(4), reason: '$ctx');
          expect(a.searchesUsed, lessThanOrEqualTo(2));
        }
      });
    });

    test('unusable JSON is retried once, never more', () async {
      final e = ScriptedEngine(
        onToolTurn: (_, i) => searches(['q$i']),
        onJsonTurn: (_) => 'nej',
      );
      await expectLater(
        AgentAnalyzer(
          engine: e,
          retriever: FakeRetriever(defaultHits),
          sections: FakeSections({}),
          libraryVersion: testVersion,
          maxRounds: AgentAnalyzer.onDeviceMaxRounds,
          contextTokens: () => 4096,
        ).ask(const AskRequest(question: 'Vatten?')),
        throwsA(isA<AiException>()),
      );
      expect(e.toolTurns.length, lessThanOrEqualTo(3));
      expect(e.jsonTurns, hasLength(2));
    });

    test('a context that is always full ends too', () async {
      var n = 0;
      final e = ScriptedEngine(
        onToolTurn: (_, _) {
          n++;
          throw const AiException(AiErrorKind.contextFull);
        },
        onJsonTurn: (_) => throw const AiException(AiErrorKind.contextFull),
      );
      await expectLater(
        AgentAnalyzer(
          engine: e,
          retriever: FakeRetriever(defaultHits),
          sections: FakeSections({}),
          libraryVersion: testVersion,
          maxRounds: AgentAnalyzer.onDeviceMaxRounds,
          contextTokens: () => 4096,
        ).ask(const AskRequest(question: 'Vatten?')),
        throwsA(isA<AiException>()),
      );
      expect(n, lessThanOrEqualTo(3));
      expect(e.jsonTurns.length, lessThanOrEqualTo(3));
    });
  });
}
