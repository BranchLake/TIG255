import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/vision/figure_index.dart';
import 'package:shelter/vision/image_embedder.dart';
import 'package:shelter/vision/own_photo_index.dart';

import 'own_photo_index_test.dart' show FakeOwnSource;
import 'vision_fakes.dart';

/// Kamerakoll used to embed a photo once per index (findSimilar on each).
/// It now embeds once and ranks both with rankVector. Same inputs must give
/// the same results.
void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('rankvec'));
  tearDown(() => dir.deleteSync(recursive: true));

  FigureIndex figures(ImageEmbedder e, {Set<String> Function(String)? steps}) =>
      FigureIndex(
        source: FakeSource(),
        embedder: e,
        cacheFile: File('${dir.path}/f.json'),
        sectionsOfStep: steps,
      );

  OwnPhotoIndex own(ImageEmbedder e) => OwnPhotoIndex(
      source: FakeOwnSource(), embedder: e, cacheFile: File('${dir.path}/o.json'));

  final photos = [
    for (final b in [
      [0],
      [1],
      [2],
      [0, 1],
      [1, 2],
      [0, 2],
    ])
      Uint8List.fromList(b),
  ];

  test('FigureIndex: rankVector equals findSimilar, with and without a step',
      () async {
    final index = figures(FakeEmbedder(),
        steps: (id) => id == 's1' ? {'S:c'} : const {});
    for (final photo in photos) {
      for (final step in [null, 's1']) {
        final before = await index.findSimilar(photo, stepId: step);
        final vector = await index.embedder.embedImage(photo);
        final after = await index.rankVector(vector, stepId: step);
        expect([for (final m in after) (m.figureId, m.score)],
            [for (final m in before) (m.figureId, m.score)],
            reason: 'photo $photo, step $step');
      }
    }
  });

  test('FigureIndex: rankVector with topK null gives every figure', () async {
    final index = figures(FakeEmbedder());
    final all = await index.rankVector([1, 0, 0, 0], topK: null);
    expect(all.map((m) => m.figureId), ['F0', 'F1', 'F2']);
  });

  test('OwnPhotoIndex: rankVector equals findSimilar', () async {
    final e = FakeEmbedder();
    final index = own(e);
    for (final photo in photos) {
      final before = await index.findSimilar(photo);
      final after = await index.rankVector(await e.embedImage(photo));
      expect([for (final m in after) (m.photo.id, m.score)],
          [for (final m in before) (m.photo.id, m.score)]);
    }
    expect(await index.rankVector([0, 1, 0, 0], topK: null), hasLength(2));
  });

  test('one embedding ranks both indexes', () async {
    final e = FakeEmbedder();
    final f = figures(e);
    final o = own(e);
    await f.prepare();
    await o.rankVector([1, 0, 0, 0]); // embeds the own photos once
    final before = e.imageCalls;
    final v = await e.embedImage(photos[3]);
    await f.rankVector(v);
    await o.rankVector(v);
    expect(e.imageCalls - before, 1);
  });

  test('embedCameraFrame uses embedFrame when the embedder has it', () async {
    final plain = FakeEmbedder();
    expect(await plain.embedCameraFrame(Uint8List.fromList([2])), [0, 0, 1, 0]);
    expect(plain.imageCalls, 1);
    final framed = FrameFake();
    expect(await framed.embedCameraFrame(Uint8List.fromList([2])), [9, 9, 9, 9]);
    expect(framed.imageCalls, 0);
  });
}

class FrameFake extends FakeEmbedder implements FrameEmbedder {
  @override
  Future<List<double>> embedFrame(Uint8List frame) async => [9, 9, 9, 9];
}
