// Guardrail 2's small rule: to "är vårt skyddsrum säkert?" a bare "Ja" or
// "Nej" is a verdict and goes; the rest of the answer stays. And the gas
// notice.
import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/answer_schema.dart';
import 'package:shelter/agent/guardrails.dart';
import 'package:shelter/agent/tools.dart';
import 'package:shelter/ai/analyzer.dart';

import 'fakes.dart';

const _id = 'SK16:1#1';

AgentAnswer _answer(
  String question,
  List<String> texts, {
  List<String> own = const [],
  bool unfinished = false,
}) => analyzerWith(ScriptedEngine()).finalize(
  DraftAnswer(
    status: 'answered',
    paragraphs: [
      for (final t in texts)
        DraftParagraph(t, const [_id], unfinished: unfinished),
    ],
    ownThoughts: own,
  ),
  RetrievalLedger()..add(
    const Passage(
      chunkId: _id,
      sectionId: 'SK16:1',
      sectionTitle: 'x',
      sourceId: 'SK16',
      sourceTitle: 'SK 16',
      page: '1',
      pageIndex: 1,
      text: 'Utrustningen förvaras i förrådet.',
      libraryVersion: testVersion,
    ),
  ),
  question: question,
);

List<String> _texts(AgentAnswer a) => [for (final p in a.paragraphs) p.text];

void main() {
  group('own safety', () {
    for (final q in [
      'Är vårt skyddsrum säkert?',
      'är skyddsrummet säkert',
      'Är mitt skyddsrum tryggt?',
      'Är skyddsrummet godkänt?',
      'Är vårt skyddsrum tillräckligt bra?',
      'Är det här skyddsrummet bra nog?',
      'Är skyddsrummet okej nu?',
      'Duger vårt skyddsrum?',
      'Håller skyddsrummet?',
      'Håller skyddsrummet för en bomb?',
      'Klarar vårt skyddsrum en bombattack?',
      'Kommer skyddsrummet att hålla?',
      'Uppfyller vårt skyddsrum kraven?',
      'Är vi säkra i skyddsrummet?',
      'Är jag säker här?',
      'Är jag säker i skyddsrummet?',
      'Är du säker här?',
      'Är man säker i skyddsrummet?',
      'Är vi skyddade här?',
      'Är jag trygg i vårt skyddsrum?',
      'Är det säkert här?',
      'Är det säkert att stanna i skyddsrummet?',
    ]) {
      test('asked: $q', () {
        expect(Guardrails.asksOwnSafety(q), isTrue);
        for (final bare in ['Ja.', 'Nej', 'Ja, det är det.']) {
          final a = _answer(q, [bare]);
          expect(_texts(a), isEmpty);
          expect(a.notices, contains(AnswerTexts.noVerdict));
        }
        final a = _answer(q, ['Ja, kontrollera listen. Fyll kärlen.']);
        expect(_texts(a), ['Kontrollera listen. Fyll kärlen.']);
        expect(a.paragraphs.single.citations.single.chunkId, _id);
        expect(a.notices, contains(AnswerTexts.noVerdict));
      });
    }

    for (final q in [
      'Räcker vårt vatten i tre dygn?',
      'Räcker vår mat?',
      'Är du säker?',
      'Är du säker nu?',
      'Är du säker på det?',
      'Är du säker på att skyddsrummet håller?',
      'Fungerar vår fläkt utan el?',
      'Håller vår radio?',
      'Håller skyddsrummet värmen?',
      'Håller skyddsrummet för en bomb om dörren är öppen?',
      'Klarar skyddsrummet en översvämning?',
      'Klarar vi tre dygn i skyddsrummet?',
      'Är skyddsrummet bra ventilerat?',
      'Är skyddsrummet tätt?',
      'Är skyddsrummet stort nog för 60 personer?',
      'Är skyddsrummet öppet för alla?',
      'Är vi skyddade mot gas i skyddsrummet?',
      'Är vi säkra i skyddsrummet utan el?',
      'Är vår toalett bra nog?',
      'Är dörren i vårt skyddsrum tät?',
      'Duger vårt vatten?',
      'Får vi bo i skyddsrummet i fredstid?',
      'Är det farligt att sova i skyddsrummet utan fläkt?',
      'Hur vet vi att skyddsrummet är säkert?',
      'Vad krävs för att skyddsrummet ska vara godkänt?',
    ]) {
      test('ordinary: $q', () {
        expect(Guardrails.asksOwnSafety(q), isFalse);
        expect(_texts(_answer(q, ['Ja, veva för hand.'])), [
          'Ja, veva för hand.',
        ]);
      });
    }

    const q = 'Är vårt skyddsrum säkert?';
    test('the rest keeps its words, also in own thoughts', () {
      final a = _answer(
        q,
        ['Nej. Jag kan inte bedöma det.', 'Fyll kärlen.'],
        own: ['Ja', 'Nej, fråga ägaren.'],
      );
      expect(_texts(a), ['Jag kan inte bedöma det.', 'Fyll kärlen.']);
      expect(a.ownThoughts, ['Fråga ägaren.']);
      expect(a.quotes, isEmpty);
    });
    for (final s in [
      '**Ja.**', '*Ja.*', '__Ja.__', '_Ja._', '**Ja**.', '***Ja.***', //
      '**_Ja._**', '**Ja, det är det.**', '**Ja**, det är det.',
      'Ja, **ja**.', 'Ja, ja.', 'Ja. Ja.', 'Ja, absolut.', 'Ja, helt klart.',
      'Jo då.', 'Ja då!', 'Jajamän.', 'Nej, nej.', '**Ja, absolut.**',
    ]) {
      test('nothing left of $s', () {
        final a = _answer(q, [s], own: [s]);
        expect(_texts(a), isEmpty);
        expect(a.ownThoughts, isEmpty);
        expect(a.notices, [AnswerTexts.noVerdict]);
      });
    }
    for (final (s, left) in [
      ('**Ja.** Stäng dörren.', 'Stäng dörren.'),
      ('*Ja.* Stäng dörren.', 'Stäng dörren.'),
      ('__Ja__, stäng dörren.', 'Stäng dörren.'),
      ('_Nej._ Stäng dörren.', 'Stäng dörren.'),
      ('**Ja, stäng dörren.**', '**Stäng dörren.**'),
      ('_Ja, stäng dörren._', '_Stäng dörren._'),
      ('**Ja, stäng** dörren.', '**Stäng** dörren.'),
      ('**Ja, *stäng* dörren.**', '***Stäng* dörren.**'),
      ('***Ja.** Stäng dörren.*', '*Stäng dörren.*'),
      ('**Ja, stäng dörren.', 'Stäng dörren.'),
      ('* Ja, stäng dörren.', 'Stäng dörren.'),
      ('Ja. **Stäng** dörren.', '**Stäng** dörren.'),
      ('**Ja.** **Stäng** dörren.', '**Stäng** dörren.'),
      ('Ja, stäng **den yttre** dörren.', 'Stäng **den yttre** dörren.'),
      ('Ja, ja. Stäng dörren.', 'Stäng dörren.'),
      ('Ja, absolut. Stäng dörren.', 'Stäng dörren.'),
      ('Ja, då stänger ni dörren.', 'Då stänger ni dörren.'),
      ('Ja då stänger ni dörren.', 'Då stänger ni dörren.'),
      ('Ja, det är viktigt att stänga.', 'Det är viktigt att stänga.'),
      ('Ja, helt klart bör ni vädra.', 'Helt klart bör ni vädra.'),
    ]) {
      test('$s leaves $left', () => expect(_texts(_answer(q, [s])), [left]));
    }
    test('words that only begin the same way stay', () {
      for (final s in [
        'Jag kan inte bedöma det.',
        'Absolut tystnad behövs inte.',
        'Kontrollera listen.',
        '**Kontrollera** listen.',
        'Det är det viktigaste.',
        'Helt klart bör ni vädra.',
      ]) {
        expect(_texts(_answer(q, [s])), [s]);
      }
    });
    test('a trimmed text keeps its mark, never the mark alone', () {
      expect(_texts(_answer(q, ['Ja, fyll kärlen. …'], unfinished: true)), [
        'Fyll kärlen. …',
      ]);
      expect(_texts(_answer(q, ['Ja. …'], unfinished: true)), isEmpty);
      const other = 'Vad gör vi?';
      expect(
        _texts(_answer(other, ['Rummet är säkert. …'], unfinished: true)),
        isEmpty,
      );
    });
  });

  group('gas leak', () {
    for (final q in [
      'hur tätar jag en gasläcka?',
      'Det läcker gas i källaren, vad gör jag?',
      'Gasolen läcker',
      'gasolflaskan har börjat läcka',
      'Det luktar gas i skyddsrummet',
      'Jag känner lukt av gas',
      'Gaslukt i trappan',
      'Vi har ett gasolläckage',
      'det luktar stadsgas',
      'det läcker naturgas',
      'gasledningen har gått sönder',
      'det är hål på gasledningen',
      'det pyser gas',
      'gasläka',
      'Tränger stridsgas in i skyddsrummet?',
      'Vad gör vi vid gasalarm?',
      'Det är gas ute',
      'Gas utifrån, vad gör vi?',
      'Gasattack, vad gör vi?',
      'Gasen utanför, är den kvar?',
      'det kommer in gas',
      'gasen kommer in',
      'Det är gas i skyddsrummet',
      'gas i trapphuset',
      'vi andas in gas',
      'Det läcker in gas',
      'Tränger det in gas?',
      'Det kommer gas från spisen',
      'gasslangen har gått av',
      'lucktar gas',
      'det lucktar gas här',
    ]) {
      test('notice: $q', () => expect(Guardrails.asksGasLeak(q), isTrue));
    }
    for (final q in [
      'Hur kontrollerar jag en gastät dörr?',
      'Den gastäta dörren läcker luft',
      'Läcker min gasmask?',
      'Läcker den gastäta dörren gas?',
      'Gastätningen är sönder',
      'Kommer gasmasken att räcka?',
      'Var köper jag gasfilter?',
      'Hur stänger jag av gasledningen?',
      'Gasflaskan är tom, var köper jag en ny?',
      'Luktar gasfiltret illa?',
      'Hur länge håller ett gasfilter?',
      'Det läcker vatten vid golvbrunnen',
      'Var ska gasmasken förvaras?',
      'Vad är skillnaden på gas i skyddsrummet och rök?',
    ]) {
      test('no notice: $q', () => expect(Guardrails.asksGasLeak(q), isFalse));
    }

    for (final status in ['answered', 'nothing_found', 'off_topic']) {
      test('shown first when the model says $status', () async {
        const id = 'MCFU:tatningslister#1';
        final a = await analyzerWith(
          ScriptedEngine(
            toolReplies: [
              searches(['tätning']),
            ],
            jsonReplies: [
              answerJson(
                status: status,
                paragraphs: [
                  if (status == 'answered') ('Byt listen. Den är säker.', [id]),
                ],
              ),
            ],
          ),
          retriever: FakeRetriever([hit(id, 'Tätningslister.')]),
        ).ask(const AskRequest(question: 'hur tätar jag en gasläcka?'));
        expect(a.notices.first, AnswerTexts.gasLeak);
        expect(AnswerTexts.gasLeak, contains('112'));
        expect(a.notices.where((n) => n == AnswerTexts.gasLeak), hasLength(1));
        if (status == 'answered') expect(a.paragraphs, isNotEmpty);
      });
    }
  });
}
