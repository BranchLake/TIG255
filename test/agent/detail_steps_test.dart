import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/detail_steps.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/guide/step_list.dart';

import 'fakes.dart';

final step = GuideStep(
  id: 'sr15.test',
  phaseId: 'fas',
  order: 1,
  title: 'Fyll vattenkärlen',
  sourceIds: ['SR15:7:41'],
);

String stepsJson(List<(String, List<String>)> steps) => jsonEncode({
  'steps': [
    for (final (t, c) in steps) {'text': t, 'citations': c},
  ],
});

DetailStepGenerator generator(ScriptedEngine engine) => DetailStepGenerator(
  engine: engine,
  retriever: FakeRetriever(defaultHits),
  sections: FakeSections({
    'SR15:7:41': [grundText, 'Del två.'],
  }),
);

void main() {
  test('keeps cited steps and drops the uncited one', () async {
    final engine = ScriptedEngine(
      jsonReplies: [
        stepsJson([
          ('Ställ fram vattenkärlen.', ['SR15:7:41#1']),
          ('Hitta på något utan källa.', []),
          ('Källa som inte hämtats.', ['SR15:9:99#1']),
          ('Fyll kärlen med dricksvatten.', ['SR15:7:41']),
        ]),
      ],
    );
    final steps = await generator(engine).generate(step);
    expect(steps.map((s) => s.text), [
      'Ställ fram vattenkärlen.',
      'Fyll kärlen med dricksvatten.',
    ]);
    expect(steps.first.citations.single.chunkId, 'SR15:7:41#1');
    // The step's own source was read before the model answered.
    final prompt = (engine.jsonTurns.single.messages.single as UserMessage);
    expect(prompt.text, contains('SR15:7:41#1'));
    expect(engine.jsonTurns.single.system, contains('aldrig'));
  });

  test('returns none when the model returns none', () async {
    final engine = ScriptedEngine(jsonReplies: [stepsJson([])]);
    expect(await generator(engine).generate(step), isEmpty);
  });

  test('drops verdicts and structural instructions', () async {
    final engine = ScriptedEngine(
      jsonReplies: [
        stepsJson([
          ('Rummet är godkänt när kärlen är fyllda.', ['SR15:7:41#1']),
          ('Borra hål i väggen för kärlen.', ['SR15:7:41#1']),
          ('Ställ kärlen vid ingången.', ['SR15:7:41#1']),
        ]),
      ],
    );
    final steps = await generator(engine).generate(step);
    expect(steps.map((s) => s.text), ['Ställ kärlen vid ingången.']);
  });

  test('limits to six steps', () async {
    final engine = ScriptedEngine(
      jsonReplies: [
        stepsJson([
          for (var i = 1; i <= 9; i++) ('Steg $i.', ['SR15:7:41#1']),
        ]),
      ],
    );
    expect(await generator(engine).generate(step), hasLength(6));
  });

  test('bad JSON twice gives a Swedish AiException', () async {
    final engine = ScriptedEngine(jsonReplies: ['inte json', '{}']);
    await expectLater(
      generator(engine).generate(step),
      throwsA(
        isA<AiException>().having(
          (e) => e.kind,
          'kind',
          AiErrorKind.badResponse,
        ),
      ),
    );
  });
}
