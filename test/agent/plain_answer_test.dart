import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/answer_schema.dart';
import 'package:shelter/agent/clarify.dart';
import 'package:shelter/agent/guardrails.dart';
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

  Map<String, Object?> claim(String text, [String id = vatten]) => {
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
      paragraphs: [DraftParagraph('Hel mening. ${'ord ' * 47}avhug', const [])],
      steps: [DraftParagraph('${'ord ' * 26}avhug', const [])],
      followUp: '${'ord ' * 31}avhug',
    ).withCleanCuts();
    expect(d.paragraphs.single.text, 'Hel mening.');
    expect(d.steps.single.text, endsWith('ord …'));
    expect(d.followUp, isEmpty);
  });
}
