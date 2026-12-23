// Tester, round 4: ordinary questions and statements close to the patterns of
// guardrail 2 that must be shown unchanged, as in the app before the filter.
import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/answer_schema.dart';
import 'package:shelter/agent/tools.dart';
import 'package:shelter/ai/analyzer.dart';

import 'fakes.dart';

const _id = 'SK16:1#1';

/// The cited paragraphs shown for a draft with [texts].
String shown(List<String> texts, {String question = 'Vad gäller?'}) {
  final ledger = RetrievalLedger()
    ..add(
      const Passage(
        chunkId: _id,
        sectionId: 'SK16:1',
        sectionTitle: 'x',
        sourceId: 'SK16',
        sourceTitle: 'SK 16',
        page: '1',
        pageIndex: 1,
        text:
            'Kärlen ska vara godkända. Godkännandemärkning krävs. Säker, '
            'säkert, säkra, trygg, ofarlig, riskfri, certifierat.',
        libraryVersion: testVersion,
      ),
    );
  final a = analyzerWith(ScriptedEngine()).finalize(
    DraftAnswer(
      status: 'answered',
      paragraphs: [
        for (final t in texts) DraftParagraph(t, const [_id]),
      ],
      quotes: const [],
      conflict: null,
      ownThoughts: const [],
      ideas: const [],
    ),
    ledger,
    question: question,
  );
  return [for (final p in a.paragraphs) p.text].join(' | ');
}

void main() {
  for (final (q, a) in [
    ('Får vi laga mat i skyddsrummet?', 'Ja, men bara med el.'),
    ('Finns det risk för kolmonoxid i skyddsrummet?', 'Ja, elda aldrig inomhus.'),
    ('Finns det risk att rören fryser?', 'Ja, om det blir under noll grader.'),
    ('Finns det risk för syrebrist om fläkten stannar?', 'Ja, veva fläkten för hand.'),
    ('Räcker vattnet i tre dygn?', 'Ja, om alla dricker tre liter om dagen.'),
    ('Räcker 300 liter vatten till 45 personer?', 'Nej, det behövs minst 450 liter.'),
    ('Skulle vi kunna ha gym i skyddsrummet?', 'Ja, i fredstid.'),
    ('Kommer vi att behöva sova där?', 'Ja, räkna med minst tre dygn.'),
    ('Är skyddsrummet öppet för alla?', 'Ja, alla får gå in vid höjd beredskap.'),
    ('Var får vi förvara gasol?', 'Gasol ska förvaras ute, aldrig i skyddsrummet.'),
  ]) {
    test('$q $a', () => expect(shown([a], question: q), a));
  }
  for (final s in [
    'Skyddsrummet är kallt på vintern, så ta med filtar.',
    'Skyddsrummet kan inte användas förrän dörren går att stänga.',
    'Skyddsrummet får inte användas om taket är sprucket.',
    'Standarden är 0,75 m² per person.',
    'Ni har ett toalettkärl per 30 personer.',
    'Ni är tre personer per skyddsplats.',
    'Är ni fler än 60 personer behövs fler toaletter.',
    'En vanlig källare skyddar sämre än ett skyddsrum.',
    'Allt som är brännbart ska bort.',
    'Var försiktig, skyddsrummet är mörkt utan el.',
  ]) {
    test(s, () => expect(shown([s]), s));
  }
}
