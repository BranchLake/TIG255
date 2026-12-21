import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/answer_schema.dart';
import 'package:shelter/agent/prompts.dart';
import 'package:shelter/ai/analyzer.dart';

import 'fakes.dart';

/// Kamerakoll's "Vad fotot visar": one row per requirement, with what the
/// photo shows, a status and the requirement's sources.
void main() {
  const vatten = 'MCF0197:iordningstallande:vattenkarl#1';
  const tathet = 'MCF0197:iordningstallande:tathet#1';

  final photo = AskPhoto(bytes: Uint8List.fromList([1, 2, 3]));

  Future<(AgentAnswer, ScriptedEngine)> ask(
    Map<String, Object?> json, {
    String question = 'Titta på fotot för steget Röj undan.',
    bool withPhoto = true,
  }) async {
    final engine = ScriptedEngine(
      toolReplies: [
        searches(['vattenkärl']),
      ],
      jsonReplies: [jsonEncode(json)],
    );
    final a = await analyzerWith(engine).ask(
      AskRequest(question: question, photos: withPhoto ? [photo] : const []),
    );
    return (a, engine);
  }

  Map<String, Object?> check(
    String point,
    String observation, {
    String status = 'ser_ut_sa',
    List<String> citations = const [vatten],
  }) => {
    'point': point,
    'citations': citations,
    'observation': observation,
    'status': status,
  };

  Map<String, Object?> draft(
    List<Map<String, Object?>> checks, {
    String status = 'answered',
  }) => {'paragraphs': [], 'photo_checks': checks, 'status': status};

  group('schema', () {
    test('photo_checks only with photos, and status stays last', () {
      expect(
        (answerSchema()['properties'] as Map).keys,
        isNot(contains('photo_checks')),
      );
      for (final idea in [false, true]) {
        final keys = (answerSchema(ideaMode: idea, photos: true)['properties']
                as Map)
            .keys
            .toList();
        expect(keys, contains('photo_checks'));
        expect(keys.last, 'status');
      }
      final items =
          (photoChecksSchema['items'] as Map)['properties'] as Map;
      expect(
        (items['status'] as Map)['enum'],
        photoCheckStatuses,
      );
    });

    test('on device, the photo rows are bounded', () {
      final s = answerSchema(onDevice: true, photos: true);
      final checks = (s['properties'] as Map)['photo_checks'] as Map;
      expect(checks['maxItems'], onDevicePhotoBounds['/photo_checks']);
    });

    test('the draft keeps well-formed rows only', () {
      final d = DraftAnswer.parse(
        jsonEncode(
          draft([
            check('Fria dörröppningar', 'Dörröppningen är tom.'),
            check('Punkt', 'Obs', status: 'kanske'),
            {'point': 1, 'observation': 'x', 'status': 'syns_inte'},
          ]),
        ),
      );
      expect(d.photoChecks, hasLength(1));
      expect(d.photoChecks.single.point, 'Fria dörröppningar');
      expect(d.photoChecks.single.citations, [vatten]);
    });
  });

  test('with a photo, the prompt asks for the rows', () async {
    final (_, engine) = await ask(draft([]));
    expect(engine.jsonTurns.single.system, contains(AgentPrompts.photoRules));
  });

  test('verified rows are kept, with their status and sources', () async {
    final (a, _) = await ask(
      draft([
        check(
          'Vattenkärl ska finnas',
          'Två vattendunkar står vid väggen.',
        ),
        check(
          'Skyddsrummet ska vara tätt',
          'En hylla står framför luckan.',
          status: 'ser_inte_ut_sa',
          citations: [tathet],
        ),
        check(
          'Genomföringar ska vara täta',
          'Genomföringarna syns inte.',
          status: 'syns_inte',
          citations: [tathet],
        ),
      ]),
    );
    expect(a.status, AnswerStatus.answered);
    expect(a.photoChecks.map((c) => c.status), [
      PhotoCheckStatus.looksSo,
      PhotoCheckStatus.looksNot,
      PhotoCheckStatus.notVisible,
    ]);
    expect(a.photoChecks.first.citations.single.chunkId, vatten);
    expect(a.sources.map((p) => p.chunkId), containsAll([vatten, tathet]));
    expect(a.text, contains(AnswerTexts.photoChecksHeading));
    expect(a.text, contains(AnswerTexts.photoChecksCaveat));
    expect(a.text, contains('En hylla står framför luckan.'));
  });

  test('rows with no verified source are dropped', () async {
    final (a, _) = await ask(
      draft([
        check('Påhittad punkt', 'Det ser bra ut.', citations: ['X:y#1']),
        check('Utan källa', 'Det ser bra ut.', citations: []),
        check('Vattenkärl ska finnas', 'Två dunkar syns.'),
      ]),
    );
    expect(a.photoChecks.map((c) => c.point), ['Vattenkärl ska finnas']);
  });

  test('a verdict on the shelter never gets through', () async {
    final (a, _) = await ask(
      draft([
        check('Skyddsrummet', 'Skyddsrummet är godkänt.'),
      ]),
    );
    for (final c in a.photoChecks) {
      expect(c.observation, isNot(contains('godkänt')));
    }
  });

  test('without a photo, rows are ignored', () async {
    final (a, engine) = await ask(
      draft([check('Vattenkärl ska finnas', 'Två dunkar syns.')]),
      withPhoto: false,
    );
    expect(a.photoChecks, isEmpty);
    expect(
      engine.jsonTurns.single.system,
      isNot(contains(AgentPrompts.photoRules)),
    );
  });

  test('a structural question is refused, without rows', () async {
    final (a, _) = await ask(
      draft([check('Vattenkärl ska finnas', 'Två dunkar syns.')]),
      question: 'Kan vi borra ett hål i skyddsrummets vägg för en fläkt?',
    );
    expect(a.status, AnswerStatus.refusedStructural);
    expect(a.photoChecks, isEmpty);
  });

  test('the rows survive the JSON round trip of the chat history', () async {
    final (a, _) = await ask(
      draft([
        check(
          'Skyddsrummet ska vara tätt',
          'En hylla står framför luckan.',
          status: 'ser_inte_ut_sa',
          citations: [tathet],
        ),
      ]),
    );
    final back = AgentAnswer.fromJson(
      jsonDecode(jsonEncode(a.toJson())) as Map<String, Object?>,
    );
    expect(back.photoChecks.single.point, 'Skyddsrummet ska vara tätt');
    expect(back.photoChecks.single.status, PhotoCheckStatus.looksNot);
    expect(back.photoChecks.single.citations.single.chunkId, tathet);
    expect(back.text, a.text);
  });

  test('old saved answers without rows still load', () async {
    final (a, _) = await ask(draft([check('Vattenkärl', 'Dunkar syns.')]));
    final json = a.toJson()..remove('photoChecks');
    expect(AgentAnswer.fromJson(json).photoChecks, isEmpty);
  });
}
