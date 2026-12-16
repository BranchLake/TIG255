import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/tools.dart';
import 'package:shelter/ai/analyzer.dart' show AskPhoto;
import 'package:shelter/vision/figure_index.dart';
import 'package:shelter/vision/find_similar_images_tool.dart';
import 'package:shelter/vision/match_level.dart';

import 'vision_fakes.dart';

void main() {
  late Directory dir;
  late File cache;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('figidx');
    cache = File('${dir.path}/v.json');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  FigureIndex make(FakeEmbedder e, [FakeSource? s, Set<String> Function(String)? st]) =>
      FigureIndex(source: s ?? FakeSource(), embedder: e, cacheFile: cache, sectionsOfStep: st);

  test('ranks by cosine and returns captions and sections', () async {
    final r = await make(FakeEmbedder()).findSimilar(Uint8List.fromList([1, 2]), topK: 2);
    expect(r.map((m) => m.figureId), ['F1', 'F2']);
    expect(r.first.score, closeTo(0.7071, 1e-3));
    expect(r.first.caption, 'Ventil');
    expect(r.first.sectionId, 'S:b');
  });

  test('step sections rank higher', () async {
    final r = await make(FakeEmbedder(), null, (_) => {'S:a'})
        .findSimilar(Uint8List.fromList([0, 1]), stepId: 's', topK: 1);
    expect(r.single.figureId, 'F0');
  });

  test('reuses the cache across instances and queries', () async {
    final e = FakeEmbedder();
    final i = make(e);
    await i.findSimilar(Uint8List.fromList([0]));
    await i.findSimilar(Uint8List.fromList([1]));
    expect(e.imageCalls, 3 + 2);
    final e2 = FakeEmbedder();
    await make(e2).findSimilar(Uint8List.fromList([0]));
    expect(e2.imageCalls, 1);
  });

  test('rebuilds on a library or model change', () async {
    await make(FakeEmbedder()).findSimilar(Uint8List.fromList([0]));
    final e = FakeEmbedder();
    await make(e, FakeSource(libraryVersion: '2')).findSimilar(Uint8List.fromList([0]));
    expect(e.imageCalls, 4);
    final e3 = FakeEmbedder(modelId: 'other');
    await make(e3, FakeSource(libraryVersion: '2')).findSimilar(Uint8List.fromList([0]));
    expect(e3.imageCalls, 4);
  });

  group('prepare', () {
    test('builds every vector once, with progress, without a photo', () async {
      final e = FakeEmbedder();
      final i = make(e);
      expect(await i.isPrepared(), isFalse);
      final seen = <({int done, int total})?>[];
      i.progress.addListener(() => seen.add(i.progress.value));
      await Future.wait([i.prepare(), i.prepare()]);
      expect(e.imageCalls, 3);
      expect(seen, [
        (done: 0, total: 3),
        (done: 1, total: 3),
        (done: 2, total: 3),
        (done: 3, total: 3),
        null,
      ]);
      expect(await i.isPrepared(), isTrue);
      await i.findSimilar(Uint8List.fromList([0]));
      expect(e.imageCalls, 4, reason: 'only the photo is embedded');
    });

    test('a new instance is prepared from the cache, without the model',
        () async {
      await make(FakeEmbedder()).prepare();
      final e = FakeEmbedder(available: false);
      final i = make(e);
      expect(await i.isPrepared(), isTrue);
      expect(e.imageCalls, 0);
    });

    test('a stopped build goes on where it was', () async {
      final e = FailingEmbedder(failAt: 3);
      await expectLater(make(e).prepare(), throwsA('stopped'));
      expect(await make(FakeEmbedder()).isPrepared(), isFalse);

      final e2 = FakeEmbedder();
      final i = make(e2);
      await i.prepare();
      expect(e2.imageCalls, 1, reason: 'F0 and F1 were saved');
      expect(await i.isPrepared(), isTrue);
    });

    test('a failed build can be retried on the same instance', () async {
      final e = FailingEmbedder(failAt: 1);
      final i = make(e);
      await expectLater(i.prepare(), throwsA('stopped'));
      expect(i.progress.value, isNull);
      e.failAt = null;
      await i.prepare();
      expect(await i.isPrepared(), isTrue);
    });
  });

  test('match levels use words and thresholds', () {
    expect(matchLevelOf(strongMatchThreshold).label, 'Stark likhet');
    expect(matchLevelOf(someMatchThreshold).label, 'Viss likhet');
    expect(matchLevelOf(0.1).label, 'Svag likhet');
  });

  group('FindSimilarImagesTool', () {
    test('formats matches for the agent', () async {
      final tool = FindSimilarImagesTool(make(FakeEmbedder()));
      final out = await tool.run({'topK': 1},
          RetrievalLedger(photos: [AskPhoto(bytes: Uint8List.fromList([1]))]));
      final m = (out['matches'] as List).single as Map;
      expect(m['figureId'], 'F1');
      expect(m['sectionId'], 'S:b');
      expect(m['likhet'], 'Stark likhet');
      expect(out['note'], contains('inte ett godkännande'));
    });

    test('falls back to a text query, and reports problems', () async {
      final tool = FindSimilarImagesTool(make(FakeEmbedder()));
      expect(((await tool.run({'query': 'dörr'}, RetrievalLedger()))['matches'] as List).first['figureId'], 'F0');
      expect((await tool.run({}, RetrievalLedger()))['error'], isNotNull);
      final off = FindSimilarImagesTool(make(FakeEmbedder(available: false)));
      expect((await off.run({'query': 'x'}, RetrievalLedger()))['error'], contains('stöds inte'));
    });
  });
}
