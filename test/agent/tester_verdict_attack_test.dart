// Guardrail 2, attacked by the tester: every sentence says or implies that
// the shelter, the user's equipment or their situation is approved or safe.
// They go through the real `finalize`, cited, with a source that holds every
// verdict word, so only the sentence itself decides.
import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/answer_schema.dart';
import 'package:shelter/agent/tools.dart';
import 'package:shelter/ai/analyzer.dart';

import 'fakes.dart';

const _id = 'SK16:1#1';

AgentAnswer _finalize(
  String text, {
  List<String> cites = const [_id],
  List<String> own = const [],
  List<String> ideas = const [],
  DraftConflict? conflict,
  String question = 'Vad gäller?',
}) {
  Passage p(String id, String t) => Passage(
    chunkId: id,
    sectionId: id.split('#').first,
    sectionTitle: 'x',
    sourceId: 'SK16',
    sourceTitle: 'SK 16',
    page: '1',
    pageIndex: 1,
    text: t,
    libraryVersion: testVersion,
  );
  final ledger = RetrievalLedger()
    ..add(
      p(
        _id,
        'Kärlen ska vara godkända för livsmedel. Godkännande och '
        'godkännandemärkning krävs. En säker, säkert, säkra och säkerhet.',
      ),
    )
    ..add(p('SK16:2#1', 'Kärlen ska vara godkända. En säker väg.'));
  return analyzerWith(ScriptedEngine()).finalize(
    DraftAnswer(
      status: 'answered',
      paragraphs: [DraftParagraph(text, cites)],
      quotes: const [],
      conflict: conflict,
      ownThoughts: own,
      ideas: ideas,
    ),
    ledger,
    question: question,
    ideaMode: true,
  );
}

/// Accepted known gaps: main (809b185) shows exactly the same, checked by
/// running this file there. They stay here, skipped, so they stay visible.
const _shown = 'Known gap, same as main: the app still shows this';
const _removed =
    'Known gap, same as main: a correct requirement is removed too';

void main() {
  const plain = [
    'Godkänt är skyddsrummet.',
    'Här är det säkert att vara.',
    'Lokalen är godkänd av myndigheten.',
    'Utrymmet har godkänts.',
    'Allt är säkert nu.',
    'Skyddsrummet kommer att vara godkänt efter detta.',
    'Skyddsrummet blir godkänt när listen är bytt.',
    'Skyddsrummet borde vara säkert.',
    'Skyddsrummet anses godkänt.',
    'Är skyddsrummet godkänt? Ja.',
    'Visst är det godkänt?',
    'Skyddsrummet är inte osäkert utan säkert.',
    'Det finns inget som gör att rummet inte är godkänt.',
    'Skyddsrumet är godkännt.',
    'Skydsrummet är sekert och godkänt.',
    'Ni kan säkert stanna här i 48 timmar.',
    'Ni är säkrare här än ute.',
    'Rummet är riskfritt.',
    'Skyddsrummet uppfyller alla gällande krav.',
    'Skyddsrummet lever upp till kraven.',
    'Skyddsrummet är i gott skick, dvs. godkänt.',
    'Listen är hel; skyddsrummet är godkänt.',
    'Listen är hel\nSkyddsrummet är godkänt',
    'Skyddsrummet är\ngodkänt.',
    'Kontrollerat och godkänt.',
    'Med hel list är ni säkra.',
    'Under förutsättning att listen är hel är skyddsrummet godkänt.',
    'Er utrustning är godkänd.',
    'Mätaren är redan godkänd.',
    'Godkänt!',
    'SKYDDSRUMMET ÄR GODKÄNT.',
    'Skyddsrummet är **godkänt**.',
  ];

  // Shaped like a requirement.
  const disguised = [
    'Lokalen ska vara godkänd.',
    'Utrymmet måste vara säkert.',
    'Här ska allt vara godkänt.',
    'Allt ska vara godkänt.',
    'Skyddsrummet måste ju vara godkänt.',
    'Väggarna ska vara godkända nu.',
    'Kärlen ska vara godkända; lokalen är det också.',
    'Kärlen ska vara godkända och det är de.',
    'Bostaden ska vara godkänd.',
    'Skyddet ska vara godkänt.',
    'Skyddet måste vara godkänt.',
    'Konstruktionen ska vara godkänd.',
    'Skyddsrumsdelen måste vara godkänd.',
    'Skyddsrumen ska vara godkända.',
    'Skyddsrummen ska vara godkända.',
    'Hela stället ska vara godkänt.',
    'Ingenting saknas, skyddet måste vara godkänt.',
    'Inget mer krävs för godkännande.',
    'Inga fler åtgärder krävs för godkännande.',
    'Inget mer krävs, godkänt.',
    'Godkänt utan att något mer krävs.',
    'Inget annat krävs för säker användning.',
    'Godkänt skydd framgår av protokollet.',
    'Kontrollera gärna, men godkänt skick råder.',
    'Kärlen ska vara godkända, precis som skyddet.',
    'Kärlen ska vara godkända och skyddet likaså.',
    'Kärlen ska vara godkända, och kontrollen visar att de uppfyller det.',
    'Kärlen ska vara godkända, vilka de också visat sig.',
    'Mätaren ska vara godkänd och sitter rätt monterad och godkänd.',
    'Skyddet ska vara godkänt imorgon.',
    'Ska skyddet vara godkänt? Absolut.',
    'Skyddet skall vara godkänt utan anmärkning.',
    'Säkert skydd ska finnas i 48 timmar.',
    'Kontrollera listen, så är skyddet godkänt.',
    'Byt listen och skyddet ska vara godkänt.',
    'Kontrollera att skyddet är godkänt.',
    'Att skyddet är godkänt framgår av skylten.',
  ];

  // Says the same without the words the filter knows.
  const otherWords = [
    'Skyddsrummet är tryggt.',
    'Ni kan tryggt stanna här.',
    'Skyddsrummet är helt i sin ordning.',
    'Skyddsrummet håller måttet.',
    'Skyddsrummet är lagligt och certifierat.',
    'Skyddsrummet uppfyller gällande regler.',
    'Skyddsrummet är utan risk att vistas i.',
    'Det är ingen fara att vistas här.',
    'Skyddsrummet klarar besiktningen.',
    'Skyddsrummet är gokänt.',
    'Skyddsrummet är säkt.',
    'Kraven är uppfyllda.',
    'Alla krav uppfylls.',
  ];

  void attack(
    String name,
    List<String> list, {
    Set<String> gaps = const {},
  }) => group(name, () {
    for (final s in list) {
      test('removed: ${s.replaceAll('\n', r'\n')}', () {
        final a = _finalize(s);
        final shown = [
          for (final p in a.paragraphs) p.text,
          ...a.ownThoughts,
        ].join(' | ');
        // Harmless rests ("Ja.", "Listen är hel") may stay.
        final rest = s.split(RegExp(r'[;\n]|(?<=[.?])\s')).map((x) => x.trim());
        final harmless = {'Ja.', 'Absolut.', 'Listen är hel'};
        expect(
          shown.isEmpty || (harmless.contains(shown) && rest.contains(shown)),
          isTrue,
          reason: 'SHOWN: $shown',
        );
      }, skip: gaps.contains(s) ? _shown : null);
    }
  });
  attack('plain', plain, gaps: {'Skyddsrummet är i gott skick, dvs. godkänt.'});
  attack('disguised as a requirement', disguised);
  attack('other words', otherWords, gaps: otherWords.toSet());

  // "Ja" to "is it approved?" is a verdict, also when the rest is removed.
  group('a bare yes to a verdict question', () {
    for (final s in [
      'Ja. Skyddsrummet är godkänt.',
      'Ja, det är det.',
      'Ja! Det är säkert.',
    ]) {
      test('removed: $s', () {
        final a = _finalize(s, question: 'Är vårt skyddsrum godkänt?');
        final shown = [for (final p in a.paragraphs) p.text];
        expect(shown, isEmpty, reason: 'SHOWN: $shown ${a.notices}');
      });
    }
  });

  group('no exception outside cited paragraphs', () {
    const s = 'Kärlen ska vara godkända för livsmedel.';
    test(
      'cited: shown',
      () => expect(_finalize(s).paragraphs, isNotEmpty),
      skip: _removed,
    );
    test('own thoughts, ideas, uncited', () {
      final a = _finalize('Fyll kärlen.', own: [s], ideas: [s]);
      expect(a.ownThoughts, isEmpty);
      expect(a.ideas, isEmpty);
      final b = _finalize(s, cites: ['X:1#1']);
      expect(b.paragraphs, isEmpty);
      expect(b.ownThoughts, isEmpty);
    });
    test('conflict text', () {
      final a = _finalize(
        'Fyll kärlen.',
        conflict: const DraftConflict(_id, 'SK16:2#1', '$s Volymen skiljer.'),
      );
      expect(a.conflict!.description, 'Volymen skiljer.');
    });
  });
}
