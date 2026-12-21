import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/vision/camera_assessment.dart';
import 'package:shelter/vision/figure_index.dart';
import 'package:shelter/vision/find_similar_images_tool.dart';

import '../agent/fakes.dart';
import 'vision_fakes.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('assess'));
  tearDown(() => dir.deleteSync(recursive: true));

  FigureIndex index() => FigureIndex(
      source: FakeSource(),
      embedder: FakeEmbedder(),
      cacheFile: File('${dir.path}/v.json'));

  test('the request carries the photo, the figures and their sections',
      () async {
    final photo = Uint8List.fromList([1]);
    final matches = await index().findSimilar(photo, topK: 2);
    final r = CameraAssessment.request(
        photo: photo, matches: matches, stepTitle: 'Ventilation');
    expect(r.photos.single.bytes, photo);
    expect(r.photos.single.extractedText, contains('Figur 2'));
    expect(r.photos.single.extractedText, contains('S:b'));
    expect(r.photos.single.extractedText, contains('Stark likhet'));
    expect(r.question, contains('Ventilation'));
    expect(r.question, contains('get_section'));
    expect(r.question, contains('Säg aldrig att något är godkänt'));
  });

  test("the step's own sections come first, and the photo is described",
      () async {
    final photo = Uint8List.fromList([1]);
    final matches = await index().findSimilar(photo, topK: 2);
    final r = CameraAssessment.request(
      photo: photo,
      matches: matches,
      stepTitle: 'Röj undan',
      stepSourceIds: const ['MCF0197:iordningstallande:rojning'],
    );
    expect(
      r.question,
      contains('(MCF0197:iordningstallande:rojning, '),
      reason: 'the step source is the first section to fetch',
    );
    expect(r.question, contains('S:b'));
    expect(r.question, contains('vad fotot faktiskt visar'));
  });

  test('the tool gets the photo of this request only, and nothing leaks',
      () async {
    final idx = index();
    final seen = <List<dynamic>>[];
    final engine = ScriptedEngine(onToolTurn: (c, turn) {
      if (turn == 0) {
        return const ModelMessage(toolCalls: [
          ToolCall(id: 'c0', name: 'find_similar_images', args: {'topK': 1}),
        ]);
      }
      final res = (c.messages.last as ToolResultsMessage).results.single;
      seen.add([res.response]);
      return const ModelMessage(text: 'Klar.');
    }, jsonReplies: [
      jsonEncode({'status': 'nothing_found', 'paragraphs': []}),
      jsonEncode({'status': 'nothing_found', 'paragraphs': []}),
    ]);
    final analyzer = AgentAnalyzer(
      engine: engine,
      retriever: FakeRetriever(defaultHits),
      sections: FakeSections({}),
      libraryVersion: testVersion,
      extraTools: [FindSimilarImagesTool(idx)],
    );
    AskRequest req(int axis) => AskRequest(
        question: 'Ser detta rätt ut?',
        photos: [AskPhoto(bytes: Uint8List.fromList([axis]))]);

    await analyzer.ask(req(2));
    expect(((seen.last.single as Map)['matches'] as List).single['figureId'], 'F2');
    // The next request has another photo: the first one is not reused.
    engine.toolTurns.clear();
    await analyzer.ask(req(0));
    expect(((seen.last.single as Map)['matches'] as List).single['figureId'], 'F0');
    // Without a photo and without a query: an error, not the old photo.
    seen.clear();
    engine.toolTurns.clear();
    await analyzer.ask(const AskRequest(question: 'Ser detta rätt ut?'));
    expect((seen.last.single as Map)['error'], isNotNull);
  });
}
