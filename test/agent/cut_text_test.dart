import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/agent/answer_schema.dart';
import 'package:shelter/agent/cut_text.dart';
import 'package:shelter/ai/analyzer.dart';

import 'fakes.dart';

void main() {
  /// [text] as the engine cuts it: the cap is where it stops.
  String? cut(String text, {bool keepStart = true}) =>
      CutText.finish(text, text.runes.length, keepStart: keepStart);

  test('a complete text is left alone', () {
    const open = 'Ja, minst 5 °C';
    expect(CutText.finish(open, 200, keepStart: false), open);
    expect(CutText.finish('${'x' * 198}.', 200, keepStart: false), hasLength(199));
    expect(cut('Fyll kärlen. Stäng locket.'), 'Fyll kärlen. Stäng locket.');
    expect(cut('Fyll kärlen (10 liter.)'), 'Fyll kärlen (10 liter.)');
  });

  test('a trimmed text always shows it, own words are dropped', () {
    expect(cut('Fyll kärlen. Locket ska vara på'), endsWith(' …'));
    expect(cut('Fyll kärlen. Stäng sedan loc', keepStart: false), isNull);
  });

  test('a unit after a number ends a sentence before a capital', () {
    expect(CutText.split('Minst 2,5 m. Bredden är 1 m.'), hasLength(2));
    expect(CutText.split('Minst 10 l. Kärlen ska stå.'), hasLength(2));
    expect(CutText.split('Ca 2,5 m. bred.'), hasLength(1));
    expect(CutText.split('Se bilaga m. Den gäller.'), hasLength(1));
  });

  test('a cut text ends at its last whole sentence', () {
    expect(cut('Fyll kärlen. Stäng sedan loc'), 'Fyll kärlen. …');
    expect(cut('Rymmer det 300 liter? Ja. Fyll '), 'Rymmer det 300 liter? Ja. …');
    expect(
      cut('Det ska vara minst 300. Kärlen ska stå på go'),
      'Det ska vara minst 300. …',
    );
  });

  test('abbreviations, decimals and pages do not end a sentence', () {
    for (final s in [
      'Använd t.ex. Tätningslist enligt sidan',
      'Höjden är ca. 2,5 m enligt handbok',
      'Läs mer i handboken på s. 95 om hur du',
      'Avståndet är 2.5 meter från väg',
      'Se kap. 7 och fig. 3 om hur dör',
    ]) {
      expect(cut(s), endsWith(' …'), reason: s);
      expect(cut(s, keepStart: false), isNull, reason: s);
    }
    // Half a number is not an end.
    expect(cut('Fyll kärlen. Minst 2.'), 'Fyll kärlen. …');
  });

  test('without a whole sentence: a word end and …, or nothing', () {
    expect(cut('Kärlen ska rymma minst 30'), 'Kärlen ska rymma minst …');
    expect(cut('Tätningslisten limmas, enligt ty'), 'Tätningslisten limmas, enligt …');
    expect(cut('Använd en fuktad trasa, men int', keepStart: false), isNull);
  });

  test('list items are whole', () {
    expect(
      cut('Gör så här:\n1. Fyll kärlen\n2. Stäng ventilen\n3. Kont'),
      'Gör så här:\n1. Fyll kärlen\n2. Stäng ventilen …',
    );
    expect(cut('Gör så här:\n- Fyll kär'), 'Gör så här:\n- Fyll …');
  });

  test('a warning is not dropped without a trace', () {
    const s = 'Ta bort locket. Men gör det aldrig när fläk';
    expect(cut(s), 'Ta bort locket. Men gör det aldrig när …');
    expect(cut(s, keepStart: false), isNull);
    expect(
      cut('Öppna ventilen. Innan dess måste du stä', keepStart: false),
      isNull,
    );
  });

  test('split gives the text back', () {
    const s = 'Ta t.ex. en list. Limma den.\n\n- Vänta 2,5 h\n- Klart!  Bra.';
    expect(CutText.split(s).join(), s);
    expect(CutText.split(s), hasLength(5));
  });

  group('on the phone', () {
    const id = 'SK16:1:1#1';
    const text =
        'Kontrollera listen noga. Tätningslisten ska vara hel och sitta fast '
        'runt hela karmen. Är den defekt ska en ny list anskaffas och sedan '
        'limmas fast på samma plats som den gamla.';
    final long = 'Kontrollera listen. ${'Listen ska sitta fast i karmen ' * 30}';
    String cap(String s, String path) =>
        s.substring(0, onDeviceSchemaBounds[path]);

    Future<AgentAnswer> ask({
      int? context = 4096,
      List<String> cites = const [id],
      String? quote,
    }) => AgentAnalyzer(
      engine: ScriptedEngine(
        toolReplies: [
          searches(['list']),
        ],
        jsonReplies: [
          jsonEncode({
            'status': 'answered',
            'paragraphs': [
              {'text': cap(long, '/paragraphs/text'), 'citations': cites},
              {
                'text': cap(long.substring(20), '/paragraphs/text'),
                'citations': cites,
              },
            ],
            'quotes': [
              if (quote != null) {'chunkId': id, 'text': quote},
            ],
            'own_thoughts': [cap(long.substring(20), '/own_thoughts/*')],
            'ideas': [cap(long.substring(20), '/ideas/*')],
          }),
        ],
      ),
      retriever: FakeRetriever([hit(id, '$text ${'Lim torkar. ' * 30}')]),
      sections: FakeSections({}),
      libraryVersion: testVersion,
      maxRounds: AgentAnalyzer.onDeviceMaxRounds,
      contextTokens: () => context,
    ).ask(const AskRequest(question: 'Hur byter jag list?', ideaMode: true));

    test('no text in the answer stops mid-sentence', () async {
      final a = await ask();
      expect(a.paragraphs.first.text, 'Kontrollera listen. …');
      expect(a.paragraphs.last.text, endsWith(' …'));
      expect(a.ownThoughts, isEmpty);
      expect(a.ideas, isEmpty);
    });

    test('an unfinished paragraph with invented sources is dropped', () async {
      final a = await ask(cites: ['PÅ:1#1']);
      expect(a.ownThoughts, isEmpty);
      expect(a.paragraphs, isEmpty);
    });

    test('a cut quote gets the rest of its sentence, verbatim', () async {
      final q = text.substring(0, onDeviceSchemaBounds['/quotes/text']);
      expect(q, isNot(endsWith('.')));
      final a = await ask(quote: q);
      expect(a.quotes.single.text, text);
    });

    test('online nothing is trimmed', () async {
      final a = await ask(context: null);
      expect(a.paragraphs.first.text.length, greaterThan(300));
      expect(a.ideas, hasLength(1));
    });
  });
}
