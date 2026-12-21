import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/answer_schema.dart';
import 'package:shelter/agent/citation_verifier.dart';
import 'package:shelter/agent/clarify.dart';
import 'package:shelter/agent/guardrails.dart';
import 'package:shelter/agent/tools.dart';
import 'package:shelter/ai/analyzer.dart';

import 'fakes.dart';

/// Short, human answers: steps, a question back when the type is unknown,
/// and no source text pasted into the reply.
void main() {
  const vatten = 'MCF0197:iordningstallande:vattenkarl#1';
  const tathet = 'MCF0197:iordningstallande:tathet#1';

  Future<AgentAnswer> ask(
    Map<String, Object?> json, {
    String question = 'Hur ställer vi i ordning vattnet?',
  }) => analyzerWith(
    ScriptedEngine(
      toolReplies: [
        searches(['x']),
      ],
      jsonReplies: [jsonEncode(json)],
    ),
  ).ask(AskRequest(question: question));

  Map<String, Object?> claim(
    String text, {
    String id = vatten,
    String source = 'Fyll upp vattenkärlen.',
  }) => {
    'source_text': source,
    'text': text,
    'citations': [id],
  };

  test('steps are kept in order, cited, and not numbered twice', () async {
    final a = await ask({
      'paragraphs': [claim('Fyll kärlen i god tid.')],
      'steps': [claim('1. Skölj kärlen.'), claim('2) Fyll dem.')],
      'follow_up': '',
      'status': 'answered',
    });
    expect(a.steps.map((s) => s.text), ['Skölj kärlen.', 'Fyll dem.']);
    expect(a.sources.single.chunkId, vatten);
    expect(a.chatText, 'Fyll kärlen i god tid.\n\n1. Skölj kärlen.\n2. Fyll dem.');
    final back = AgentAnswer.fromJson(
      jsonDecode(jsonEncode(a.toJson())) as Map<String, Object?>,
    );
    expect(back.text, a.text);
  });

  test('an uncited step is never shown as a step', () async {
    final a = await ask({
      'paragraphs': [claim('Fyll kärlen.')],
      'steps': [
        {'text': 'Ställ kärlen i skuggan.', 'citations': <String>[]},
      ],
      'status': 'answered',
    });
    expect(a.steps, isEmpty);
    expect(a.ownThoughts, ['Ställ kärlen i skuggan.']);
  });

  group('a real citation does not excuse an invented claim', () {
    const tat = 'Kontrollera att alla genomföringar är';

    test('a step whose source words are not in the source removes the steps',
        () async {
      final a = await ask({
        'paragraphs': [claim('Fyll kärlen.')],
        'steps': [
          claim('Fyll kärlen.'),
          claim('Stäng locket.', source: 'Locket ska stängas efteråt.'),
        ],
        'status': 'answered',
      });
      expect(a.paragraphs.single.text, 'Fyll kärlen.');
      expect(a.steps, isEmpty);
    });

    test('steps for protective equipment come with a reminder', () async {
      final a = await ask({
        'paragraphs': <Object>[],
        'steps': [
          claim('Kontrollera genomföringarna.', id: tathet, source: tat),
        ],
        'status': 'answered',
      }, question: 'Hur gör jag skyddsrummet tätt?');
      expect(a.steps, hasLength(1));
      expect(a.notices, [AnswerTexts.compareSteps]);
      expect(Guardrails.verdict.hasMatch('Titta efter godkännandemärkning.'),
          isFalse);
      expect(Guardrails.verdict.hasMatch('Filtret är godkänt.'), isTrue);
    });

    test('filters: one invented step removes the whole procedure', () async {
      final a = await ask({
        'paragraphs': [
          claim('Skyddsrummet måste vara tätt.', id: tathet, source: tat),
        ],
        'steps': [
          claim('Kontrollera genomföringarna.', id: tathet, source: tat),
          claim('Öppna locket till filtret.', id: tathet, source: tat),
        ],
        'status': 'answered',
      }, question: 'Hur byter jag FAG-filtret?');
      expect(a.paragraphs.single.text, 'Skyddsrummet måste vara tätt.');
      expect(a.steps, isEmpty);
      expect(a.notices, contains(AnswerTexts.stepsNotInSources));
    });

    test('small copying slips are fine, an invented sentence is not', () {
      final ledger = RetrievalLedger();
      final p = Passage(
        chunkId: 'A:1#1',
        sectionId: 'A:1',
        sectionTitle: 'A',
        sourceId: 'A',
        sourceTitle: 'A',
        page: '1',
        pageIndex: 1,
        text: 'finns gas- och dimfilter ska dessa bytas till\nfilter typ FAG. '
            'De gamla\nfiltren ska destrueras.',
        libraryVersion: testVersion,
      );
      ledger.add(p);
      final v = CitationVerifier(ledger);
      expect(
        v.basis('Gas‑ och dimfilter ska dessa bytas till filter typ FAG', [p]),
        p,
      );
      expect(v.basis('De gamla filtren ska destrueras.', []), p);
      expect(v.basis('Öppna locket och lyft ut filtret.', [p]), isNull);
    });

    test('an action the source never mentions is spotted', () {
      Passage p(String text) => Passage(
        chunkId: 'A:1#1',
        sectionId: 'A:1',
        sectionTitle: 'A',
        sourceId: 'A',
        sourceTitle: 'A',
        page: '1',
        pageIndex: 1,
        text: text,
        libraryVersion: testVersion,
      );
      final source = [p('Skyddsfilter ska demonteras och läggas i ny '
          'förpackning. Ta sedan bort gummiproppen.')];
      for (final s in [
        'Ta bort filtret.',
        'Demontera filtret.',
      ]) {
        expect(Guardrails.inventsAction(s, source), isFalse, reason: s);
      }
      for (final s in [
        'Koppla bort strömmen.',
        'Öppna panelen till filtret.',
        'Skruva loss filtret.',
        'Stäng av aggregatet.',
      ]) {
        expect(Guardrails.inventsAction(s, source), isTrue, reason: s);
      }
    });
  });

  test('a structural question gets no steps', () async {
    final a = await ask({
      'paragraphs': <Object>[],
      'steps': [claim('Borra i väggen.')],
      'status': 'answered',
    }, question: 'Hur borrar jag hål i skyddsrummets vägg?');
    expect(a.status, AnswerStatus.refusedStructural);
    expect(a.steps, isEmpty);
    expect(a.followUp, isNull);
  });

  group('question back', () {
    test('needs_info shows only the question', () async {
      final a = await ask({
        'paragraphs': <Object>[],
        'follow_up': 'Är dörren av typ 1 eller typ 2? Skicka gärna en bild.',
        'status': 'needs_info',
      });
      expect(a.status, AnswerStatus.needsInfo);
      expect(a.text, 'Är dörren av typ 1 eller typ 2? Skicka gärna en bild.');
    });

    test('an unusable question becomes the fixed one', () async {
      final a = await ask({
        'paragraphs': <Object>[],
        'follow_up': 'Ta bort filtret och titta på det. Kan du ta ut filtret?',
        'status': 'needs_info',
      });
      expect(a.followUp, AnswerTexts.askForModel);
    });

    test('it may ask, but not instruct or judge', () {
      for (final q in [
        'Ser du vilken modell det är?',
        'Är ventilen öppen eller stängd?',
        'Vill du montera eller byta filtret?',
        'Ta en bild av ventilen, så hjälper jag dig vidare.',
        AnswerTexts.askForModel,
      ]) {
        for (final s in Guardrails.sentences(q)) {
          expect(Guardrails.isSafeQuestion(s), isTrue, reason: s);
        }
      }
      for (final q in [
        'Filtret håller i tio år.',
        'Kan du ta bort filtret?',
        'Kan du tejpa över ventilen?',
        'Skyddsrummet är säkert, eller hur?',
        'Har du provat att tända en gasolvärmare?',
      ]) {
        expect(Guardrails.isSafeQuestion(q), isFalse, reason: q);
      }
    });
  });

  group('the app asks for the type itself', () {
    AskRequest r(String q, [List<ChatTurn> history = const []]) =>
        AskRequest(question: q, history: history);

    test('before any AI call', () async {
      final e = ScriptedEngine();
      final a = await analyzerWith(
        e,
      ).ask(r('Hur byter jag filtret på ventilen?'));
      expect(a.status, AnswerStatus.needsInfo);
      expect(a.followUp, Clarify.filter);
      expect(e.toolTurns, isEmpty);
      expect(e.jsonTurns, isEmpty);
    });

    test('for filters and valves of an unknown type', () {
      expect(
        Clarify.questionFor(r('hur skall ventilen på dörren monteras')),
        Clarify.valve,
      );
      expect(
        Clarify.questionFor(r('Hur sätter jag dit skyddsfiltret?')),
        Clarify.filter,
      );
    });

    test('not when the type is known or the question is another', () {
      for (final q in [
        'Hur byter jag FAG-filtret?',
        'Hur monteras övertrycksventilen?',
        'Hur byter jag filtret? Det är ett sandfilter.',
        'Hur ofta byts filtret?',
        'Varför behövs filtret?',
        'Hur fungerar filtret?',
        'Hur monterar jag ventilationsaggregatet?',
        'Hur fyller jag vattenkärlen?',
      ]) {
        expect(Clarify.questionFor(r(q)), isNull, reason: q);
      }
    });

    test('only once, and the reply goes to the AI with the history', () async {
      const q = 'Hur byter jag filtret?';
      const history = [
        ChatTurn(ChatRole.user, q),
        ChatTurn(ChatRole.assistant, Clarify.filter),
      ];
      expect(Clarify.questionFor(r(q, history)), isNull);
      final e = ScriptedEngine();
      await analyzerWith(e).ask(r('Vet inte', history));
      final sent = (e.jsonTurns.single.messages.single as UserMessage).text;
      expect(sent, contains(q));
      expect(sent, contains('motfråga'));
      // Asked once is enough: the model can't ask again.
      final props = answerSchema(mayAsk: false)['properties'] as Map;
      expect(props.keys, isNot(contains('follow_up')));
      expect((props['status'] as Map)['enum'], isNot(contains('needs_info')));
      expect(props.keys.last, 'status');
      expect(e.jsonTurns.single.system, isNot(contains('follow_up')));
      // The model didn't search, so the app did.
      expect(sent, contains('[$vatten]'));
    });
  });

  test('copied source text is not shown as the AI\'s own thoughts', () async {
    final a = await ask({
      'paragraphs': [claim('Fyll kärlen.')],
      'own_thoughts': ['59\n$tathetText', 'Märk kärlen med datum.'],
      'status': 'answered',
    });
    expect(a.ownThoughts, ['Märk kärlen med datum.']);
    expect(a.notices, isEmpty);
  });

  test('a conflict without a word on what differs is dropped', () async {
    final a = await ask({
      'paragraphs': [claim('Fyll kärlen.')],
      'conflict': {'firstChunkId': vatten, 'secondChunkId': tathet},
      'status': 'answered',
    });
    expect(a.conflict, isNull);
    expect(a.notices, isEmpty);
  });

  test('texts cut off by the phone\'s limits end cleanly', () {
    final d = DraftAnswer(
      status: 'answered',
      paragraphs: [DraftParagraph('Hel mening. ${'ord ' * 55}avhug', const [])],
      steps: [DraftParagraph('${'ord ' * 21}avhug', const [])],
      followUp: '${'ord ' * 31}avhug',
    ).withCleanCuts();
    expect(d.paragraphs.single.text, 'Hel mening.');
    expect(d.steps.single.text, endsWith('ord …'));
    expect(d.followUp, isEmpty);
  });
}
