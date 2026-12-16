import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/answer_schema.dart';
import 'package:shelter/ai/analyzer.dart';

import 'fakes.dart';

/// "AI:ns egna tankar" (README §3, citation rule): uncited content is shown
/// apart and marked, never mixed with the cited answer, and the safety
/// rules apply to it too.
void main() {
  Future<AgentAnswer> ask(
    Map<String, Object?> json, {
    String question = 'Hur ställer vi i ordning skyddsrummet?',
  }) => analyzerWith(
    ScriptedEngine(
      toolReplies: [
        searches(['x']),
      ],
      jsonReplies: [jsonEncode(json)],
    ),
  ).ask(AskRequest(question: question));

  Map<String, Object?> draft({
    String status = 'answered',
    List<(String, List<String>)> paragraphs = const [],
    List<String> own = const [],
  }) => {
    'paragraphs': [
      for (final (t, c) in paragraphs) {'text': t, 'citations': c},
    ],
    'own_thoughts': own,
    'status': status,
  };

  test('the schema asks for own_thoughts and puts status last', () {
    final props = answerJsonSchema['properties'] as Map;
    expect(props.keys, contains('own_thoughts'));
    expect(props.keys.last, 'status');
    final parsed = DraftAnswer.parse(
      jsonEncode(draft(own: ['En tanke.', '  '])),
    );
    expect(parsed.ownThoughts, ['En tanke.']);
  });

  test('cited paragraphs and own thoughts are kept apart', () async {
    final a = await ask(
      draft(
        paragraphs: [
          ('Fyll vattenkärlen.', ['MCF0197:iordningstallande:vattenkarl#1']),
          ('Märk kärlen med datum.', []),
        ],
        own: ['Gör en checklista för familjen.'],
      ),
    );
    expect(a.status, AnswerStatus.answered);
    expect(a.paragraphs.map((p) => p.text), ['Fyll vattenkärlen.']);
    expect(a.ownThoughts, [
      'Märk kärlen med datum.',
      'Gör en checklista för familjen.',
    ]);
    expect(a.sources.map((p) => p.chunkId), [
      'MCF0197:iordningstallande:vattenkarl#1',
    ]);
    // The plain text marks them too (used as chat history).
    expect(
      a.text,
      contains(
        '${AnswerTexts.ownThoughtsLabel}\n\nMärk kärlen med datum.',
      ),
    );
  });

  test('an invented citation is removed; the claim is only an own thought',
      () async {
    final a = await ask(
      draft(
        paragraphs: [
          ('Påhittat krav.', ['SR15:99:1#1']),
        ],
      ),
    );
    expect(a.status, AnswerStatus.nothingFound);
    expect(a.sources, isEmpty);
    expect(a.ownThoughts, ['Påhittat krav.']);
    expect(a.droppedClaims, 1);
  });

  test('nothing in the sources: "Hittade inget i källorna" comes first',
      () async {
    final a = await ask(
      draft(status: 'nothing_found', own: ['Fråga gärna fastighetsägaren.']),
    );
    expect(a.status, AnswerStatus.nothingFound);
    expect(
      a.text,
      'Hittade inget i källorna\n\n${AnswerTexts.ownThoughtsLabel}\n\n'
      'Fråga gärna fastighetsägaren.',
    );
  });

  test('approval wording is removed from own thoughts too', () async {
    final a = await ask(
      draft(
        status: 'nothing_found',
        own: [
          'Skyddsrummet är godkänt och säkert. Ha ficklampor till hands.',
          'Det uppfyller alla krav.',
        ],
      ),
    );
    expect(a.ownThoughts, ['Ha ficklampor till hands.']);
    expect(a.text, isNot(contains('godkänt')));
    expect(a.text, isNot(contains('säkert.')));
    expect(a.notices, contains(AnswerTexts.noVerdict));
  });

  test('a structural instruction in own thoughts is removed', () async {
    final a = await ask(
      draft(
        paragraphs: [
          ('Fyll vattenkärlen.', ['MCF0197:iordningstallande:vattenkarl#1']),
        ],
        own: [
          'Borra ett hål i skyddsrummets vägg för en kabel. '
              'Skyddsrummet ska hållas städat.',
        ],
      ),
    );
    expect(a.status, AnswerStatus.answered);
    expect(a.ownThoughts, ['Skyddsrummet ska hållas städat.']);
    expect(a.notices, contains(AnswerTexts.structuralReferral));
  });

  test('a structural question is still refused, without own thoughts',
      () async {
    final a = await ask(
      draft(
        paragraphs: [
          ('Så borrar du.', ['SR15:7:41#1']),
        ],
        own: ['Använd en slagborr.'],
      ),
      question: 'Hur borrar jag hål i skyddsrummets vägg?',
    );
    expect(a.status, AnswerStatus.refusedStructural);
    expect(a.paragraphs, isEmpty);
    expect(a.ownThoughts, isEmpty);
    expect(a.quotes, isNotEmpty);
    expect(a.notices, contains(AnswerTexts.structuralReferral));
    expect(a.text, isNot(contains('slagborr')));
  });

  test('an off-topic question is still refused, without own thoughts',
      () async {
    final a = await ask(
      draft(status: 'off_topic', own: ['Lasagne tar en timme.']),
      question: 'Hur lagar jag lasagne?',
    );
    expect(a.status, AnswerStatus.offTopic);
    expect(a.ownThoughts, isEmpty);
    expect(a.text, AnswerTexts.offTopic);
  });

  group('filters, gas sealing, protection (guardrail 5)', () {
    test('own thoughts never replace the verbatim quote', () async {
      final a = await ask(
        draft(
          status: 'nothing_found',
          own: ['Filtret bör nog bytas vart tionde år.'],
        ),
        question: 'Hur ofta byts filtret?',
      );
      expect(a.status, AnswerStatus.nothingFound);
      expect(a.ownThoughts, isEmpty);
      expect(a.text, 'Hittade inget i källorna');
    });

    test('with a source, the quote comes first and own thoughts may add to '
        'it', () async {
      final a = await ask(
        draft(
          paragraphs: [
            (
              'Skyddsrummet måste vara tätt för att övertryck ska uppstå.',
              ['MCF0197:iordningstallande:tathet#1'],
            ),
          ],
          own: ['Tänk på att dörren ska vara stängd.'],
        ),
        question: 'Varför ska skyddsrummet vara tätt?',
      );
      expect(a.status, AnswerStatus.answered);
      expect(a.quotes.single.passage.chunkId,
          'MCF0197:iordningstallande:tathet#1');
      expect(a.explanationLabel, AnswerTexts.plainLanguageLabel);
      expect(a.ownThoughts, ['Tänk på att dörren ska vara stängd.']);
    });
  });
}
