// Edge cases of the wrong-length recovery in FigureIndex (_readCache, _load,
// _rank), with fake embedders. The real model is not exercised here.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/tools.dart';
import 'package:shelter/vision/figure_index.dart';
import 'package:shelter/vision/find_similar_images_tool.dart';

import 'vision_fakes.dart';

/// Image vectors have 4 dims (as [FakeEmbedder]); text vectors have
/// [textDims]. Models whose text and image heads differ in size.
class TextLengthEmbedder extends FakeEmbedder {
  TextLengthEmbedder({this.textDims = 8});
  final int textDims;

  @override
  Future<List<double>> embedText(String text) async =>
      [1, ...List<double>.filled(textDims - 1, 0)];
}

/// Returns an empty vector for the image bytes `[emptyFor]`.
class EmptyForOneEmbedder extends FakeEmbedder {
  EmptyForOneEmbedder(this.emptyFor);
  final int emptyFor;

  @override
  Future<List<double>> embedImage(Uint8List b) async {
    if (b.length == 1 && b.first == emptyFor) {
      imageCalls++;
      return const [];
    }
    return super.embedImage(b);
  }
}

/// [n] figures; image bytes `[k % 4]`.
class ManySource extends FakeSource {
  ManySource(this.n);
  final int n;

  @override
  Future<List<FigureRecord>> figures() async => [
        for (var k = 0; k < n; k++)
          FigureRecord(
              id: 'M$k', label: 'Figur $k', sectionId: 'S:$k', assetPath: 'm$k'),
      ];

  @override
  Future<Uint8List> imageBytes(FigureRecord f) async =>
      Uint8List.fromList([int.parse(f.id.substring(1)) % 4]);
}

/// Hangs (never completes) on image call number [hangAt].
class HangingEmbedder extends FakeEmbedder {
  HangingEmbedder(this.hangAt);
  final int hangAt;

  @override
  Future<List<double>> embedImage(Uint8List b) {
    if (imageCalls + 1 == hangAt) return Completer<List<double>>().future;
    return super.embedImage(b);
  }
}

void main() {
  late Directory dir;
  late File cache;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('figrecovery');
    cache = File('${dir.path}/figure_vectors.json');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  FigureIndex make(FakeEmbedder e, {FigureSource? source}) => FigureIndex(
      source: source ?? FakeSource(), embedder: e, cacheFile: cache);

  void writeCache(Map<String, List<num>> vectors) =>
      cache.writeAsStringSync(jsonEncode({
        'libraryVersion': '1',
        'modelId': 'fake-1',
        'vectors': vectors,
      }));

  Map<String, dynamic> cachedVectors() =>
      (jsonDecode(cache.readAsStringSync()) as Map)['vectors']
          as Map<String, dynamic>;

  group('cache edge cases', () {
    test('every cached vector empty: not prepared, rebuilt, search works',
        () async {
      writeCache({'F0': [], 'F1': [], 'F2': []});
      expect(await make(FakeEmbedder()).isPrepared(), isFalse);
      final e = FakeEmbedder();
      final r = await make(e).findSimilar(Uint8List.fromList([2]));
      expect(r.first.figureId, 'F2');
      expect(e.imageCalls, 3 + 1);
      expect(await make(FakeEmbedder()).isPrepared(), isTrue);
    });

    test('an empty vectors map: not prepared, rebuilt', () async {
      writeCache({});
      expect(await make(FakeEmbedder()).isPrepared(), isFalse);
      final e = FakeEmbedder();
      await make(e).prepare();
      expect(e.imageCalls, 3);
      expect(cachedVectors(), hasLength(3));
    });

    test('a tie between two lengths, the stale one first: recovers',
        () async {
      writeCache({
        'F0': [1, 0], // stale, listed first
        'F1': [0, 1, 0, 0], // the model's length
      });
      expect(await make(FakeEmbedder()).isPrepared(), isFalse);
      final e = FakeEmbedder();
      final r = await make(e).findSimilar(Uint8List.fromList([0]));
      expect(r.first.figureId, 'F0');
      expect(r.first.score, closeTo(1, 1e-12));
      for (final v in cachedVectors().values) {
        expect(v, hasLength(4));
      }
    });

    test('most cached vectors stale (model changed under the same id): '
        'all end up at the model length', () async {
      writeCache({
        'F0': [1, 0],
        'F1': [0, 1],
        'F2': [0, 0, 1, 0], // the only fresh one, in the minority
      });
      final i = make(FakeEmbedder());
      expect(await i.isPrepared(), isFalse);
      await i.prepare();
      for (final v in cachedVectors().values) {
        expect(v, hasLength(4));
      }
      expect(await make(FakeEmbedder()).isPrepared(), isTrue);
      final r = await i.findSimilar(Uint8List.fromList([2]));
      expect(r.first.figureId, 'F2');
    });
  });

  group('progress is saved partway', () {
    test('a build killed after 34 of 40 figures has 32 on disk, and a new '
        'start embeds only the rest', () async {
      final source = ManySource(40);
      final e = HangingEmbedder(35); // figures 0..33 done, 34 hangs forever
      unawaited(make(e, source: source).prepare());
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(cachedVectors(), hasLength(32),
          reason: 'saved after every ${FigureIndex.saveEvery} vectors');

      final e2 = FakeEmbedder();
      final i = make(e2, source: source);
      expect(await i.isPrepared(), isFalse);
      await i.prepare();
      expect(e2.imageCalls, 8);
      expect(cachedVectors(), hasLength(40));
    });
  });

  group('_rank rebuild', () {
    test('a text query of another length than the image vectors does not '
        'wipe and re-embed the prepared library', () async {
      final e = TextLengthEmbedder();
      final i = make(e);
      await i.prepare();
      expect(e.imageCalls, 3);
      // findSimilarToText is what the agent tool find_similar_images uses.
      try {
        await i.findSimilarToText('skyddsdörr');
      } catch (_) {
        // Failing is acceptable here; throwing away the library is not.
      }
      expect(e.imageCalls, 3,
          reason: 'a text search must not re-embed every library figure');
      expect(cachedVectors(), hasLength(3));
      for (final v in cachedVectors().values) {
        expect(v, hasLength(4));
      }
    });

    test('repeated text searches with another length do not rebuild each '
        'time', () async {
      final e = TextLengthEmbedder();
      final i = make(e);
      await i.prepare();
      for (var k = 0; k < 3; k++) {
        try {
          await i.findSimilarToText('filter');
        } catch (_) {}
      }
      expect(e.imageCalls, 3);
    });

    test('two searches at once on a stale-length cache share one rebuild',
        () async {
      // Complete cache, but every vector has the old length 2.
      writeCache({
        'F0': [1, 0],
        'F1': [0, 1],
        'F2': [1, 1],
      });
      final e = FakeEmbedder();
      final i = make(e);
      expect(await i.isPrepared(), isTrue,
          reason: 'a uniform stale length cannot be seen without the model');
      final rs = await Future.wait([
        i.findSimilar(Uint8List.fromList([0])),
        i.findSimilar(Uint8List.fromList([1])),
      ]);
      expect(rs[0].first.figureId, 'F0');
      expect(rs[1].first.figureId, 'F1');
      expect(e.imageCalls, 3 + 2,
          reason: 'each figure embedded once, plus the two photos');
    });

    test('a search during a running prepare() joins it and does not '
        'start a second build', () async {
      final e = FakeEmbedder();
      final i = make(e);
      final p = i.prepare();
      final r = await i.findSimilar(Uint8List.fromList([1]));
      await p;
      expect(r.first.figureId, 'F1');
      expect(e.imageCalls, 3 + 1);
    });

    test('a figure whose fresh vector is empty does not throw away the '
        'good cached vectors, nor rebuild on every search', () async {
      writeCache({
        'F0': [1, 0, 0, 0],
        'F1': [0, 1, 0, 0],
      });
      final e = EmptyForOneEmbedder(2); // F2 embeds to []
      final i = make(e);
      try {
        await i.prepare();
      } catch (_) {}
      for (var k = 0; k < 2; k++) {
        try {
          await i.findSimilar(Uint8List.fromList([0]));
        } catch (_) {}
      }
      // F2 tried at most once per call (prepare + 2 searches) plus 2
      // photos; F0 and F1 must never be embedded again.
      expect(e.imageCalls, lessThanOrEqualTo(3 + 2));
    });
  });

  group('round 2', () {
    test('a text query of another length returns no matches, and a photo '
        'search afterwards still works without re-embedding', () async {
      final e = TextLengthEmbedder();
      final i = make(e);
      await i.prepare();
      expect(await i.findSimilarToText('skyddsdörr'), isEmpty);
      final r = await i.findSimilar(Uint8List.fromList([2]));
      expect(r.first.figureId, 'F2');
      expect(e.imageCalls, 3 + 1);
    });

    test('the agent tool reports an empty match list for a text query of '
        'another length, not an error', () async {
      final i = make(TextLengthEmbedder());
      await i.prepare();
      final out =
          await FindSimilarImagesTool(i).run({'query': 'dörr'}, RetrievalLedger());
      expect(out['error'], isNull);
      expect(out['matches'], isEmpty);
    });

    test('an empty query vector fails the search, cache untouched', () async {
      final e = EmptyForOneEmbedder(3); // the photo [3] embeds to []
      final i = make(e);
      await i.prepare();
      await expectLater(
          i.findSimilar(Uint8List.fromList([3])), throwsStateError);
      expect(cachedVectors(), hasLength(3));
      expect(e.imageCalls, 3 + 1);
    });

    test('an empty fresh vector fails the build with the done ones saved; '
        'a retry with a working model embeds only the rest', () async {
      final e = EmptyForOneEmbedder(1); // F1 embeds to []
      final i = make(e);
      await expectLater(i.prepare(), throwsStateError);
      expect(i.progress.value, isNull);
      expect(cachedVectors().keys, ['F0']);
      expect(await make(FakeEmbedder()).isPrepared(), isFalse);
      // Same model again: fails again (honest), still not stuck in a loop.
      await expectLater(i.prepare(), throwsStateError);
      expect(e.imageCalls, 1 + 1 + 1, reason: 'F0, F1, then F1 again');
      // A working model (e.g. after a reinstall) recovers.
      final ok = FakeEmbedder();
      final j = make(ok);
      await j.prepare();
      expect(ok.imageCalls, 2);
      expect(await make(FakeEmbedder()).isPrepared(), isTrue);
    });

    test('three photo searches at once on a stale-length cache share one '
        'rebuild', () async {
      writeCache({
        'F0': [1, 0],
        'F1': [0, 1],
        'F2': [1, 1],
      });
      final e = FakeEmbedder();
      final i = make(e);
      final p = i.prepare(); // the background catch-up, at the same time
      final rs = await Future.wait([
        for (final n in [0, 1, 2]) i.findSimilar(Uint8List.fromList([n])),
      ]);
      await p;
      expect([for (final r in rs) r.first.figureId], ['F0', 'F1', 'F2']);
      expect(e.imageCalls, 3 + 3);
      expect(await make(FakeEmbedder()).isPrepared(), isTrue);
    });
  });
}
