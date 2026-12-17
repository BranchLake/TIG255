// Checks of the figure-embedding pipeline (Issue #9) against the real
// bundled library, with deterministic fake embedders. The real model
// (EmbeddingGemma on an ARM64 phone) is not exercised here.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/vision/figure_index.dart';
import 'package:shelter/vision/image_embedder.dart';
import 'package:shelter/vision/match_level.dart';

import '../ui/guide/guide_test_app.dart';
import 'vision_fakes.dart';

/// Same bytes give the same vector; different images give clearly
/// different ones. 64 dims, a byte-position fingerprint.
class FingerprintEmbedder implements ImageEmbedder {
  FingerprintEmbedder({this.modelId = 'fp-1', this.available = true});

  @override
  String modelId;
  bool available;
  int imageCalls = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<List<double>> embedImage(Uint8List b) async {
    if (!available) throw StateError('model not installed');
    imageCalls++;
    final v = List<double>.filled(64, 0);
    for (var i = 0; i < b.length; i++) {
      v[(i * 31 + b[i]) % 64] += (b[i] + 1) / 256;
    }
    return v;
  }

  @override
  Future<List<double>> embedText(String text) async =>
      embedImage(Uint8List.fromList(utf8.encode(text)));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late File cache;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('figpipe');
    cache = File('${dir.path}/figure_vectors.json');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  group('real library', () {
    test('all 177 figures with an image are offered, and every image is '
        'bundled and decodes', () async {
      final source = LibraryFigureSource(loadRealGuide().library);
      final figures = await source.figures();
      expect(figures, hasLength(177));
      expect(figures.map((f) => f.id).toSet(), hasLength(177));
      final failed = <String>[];
      for (final f in figures) {
        try {
          final bytes = await source.imageBytes(f);
          final codec = await ui.instantiateImageCodec(bytes);
          final frame = await codec.getNextFrame();
          expect(frame.image.width, greaterThan(0));
          frame.image.dispose();
        } catch (e) {
          failed.add('${f.id}: $e');
        }
      }
      expect(failed, isEmpty);
    });

    test('the #9 key parts have library figures', () async {
      final ids = (await LibraryFigureSource(loadRealGuide().library)
              .figures())
          .map((f) => f.id)
          .toSet();
      expect(ids, containsAll([
        'SK16:fig03.1a', // Skyddsdörr
        'MCFU:bild-gastat-dorr', // Gastät dörr
        'SK16:fig13.1', // Ventilationsaggregat
        'MCFU:bild-ventaggr-1', // Ventilationsaggregat (photo)
        'MCFU:bild-gas-o-dimfilter', // Gas- och dimfilter
        'MCFU:bild-fag-filterny', // FAG-filter
        'MCFU:bild-fast-overtrycksventil', // Fast övertrycksventil
        'SK16:fig05.1', // Genomföring med övertrycksventil
      ]));
    });

    test('embeds every figure once, then a photo equal to a figure ranks '
        'that figure first', () async {
      final source = LibraryFigureSource(loadRealGuide().library);
      final e = FingerprintEmbedder();
      final index =
          FigureIndex(source: source, embedder: e, cacheFile: cache);
      final figures = await source.figures();
      for (final id in [
        'SK16:fig03.1a',
        'SK16:fig13.1',
        // Not MCFU:bild-gas-o-dimfilter: its file is byte-identical to
        // MCFU:bild-gas-o-dimfilter-3, so the two always tie.
        'MCFU:bild-fag-filterny',
        'MCFU:bild-fast-overtrycksventil',
      ]) {
        final fig = figures.firstWhere((f) => f.id == id);
        final r = await index.findSimilar(await source.imageBytes(fig));
        expect(r.first.figureId, id);
        expect(r.first.score, closeTo(1, 1e-9));
        expect(r.first.level, MatchLevel.strong);
        expect(r[1].score, lessThan(1 - 1e-6));
      }
      expect(index.embeddedCount, 177);
      // Cache on disk holds every figure, stamped with model and version.
      final json = jsonDecode(cache.readAsStringSync()) as Map;
      expect(json['modelId'], 'fp-1');
      expect(json['libraryVersion'], source.libraryVersion);
      expect((json['vectors'] as Map), hasLength(177));
      // A second app start reuses it: no figure is embedded again.
      final e2 = FingerprintEmbedder();
      final again =
          FigureIndex(source: source, embedder: e2, cacheFile: cache);
      await again.findSimilar(Uint8List.fromList([1, 2, 3]));
      expect(again.embeddedCount, 0);
      expect(e2.imageCalls, 1);
    });
  });

  group('cosine similarity', () {
    test('identical, orthogonal, opposite, scaled, zero', () {
      expect(cosineSimilarity([1, 2, 3], [1, 2, 3]), closeTo(1, 1e-12));
      expect(cosineSimilarity([1, 0], [0, 1]), 0);
      expect(cosineSimilarity([1, 2], [-1, -2]), closeTo(-1, 1e-12));
      expect(cosineSimilarity([1, 2], [10, 20]), closeTo(1, 1e-12));
      expect(cosineSimilarity([0, 0], [1, 1]), 0);
      expect(cosineSimilarity([1, 1], [1, 0]), closeTo(0.70710678, 1e-8));
      expect(() => cosineSimilarity([1], [1, 2]), throwsArgumentError);
    });
  });

  group('cache', () {
    FigureIndex make(ImageEmbedder e) =>
        FigureIndex(source: FakeSource(), embedder: e, cacheFile: cache);

    test('a corrupt cache file is rebuilt and rewritten', () async {
      cache.writeAsStringSync('{"libraryVersion": "1", "modelId": "fa');
      final e = FakeEmbedder();
      await make(e).findSimilar(Uint8List.fromList([0]));
      expect(e.imageCalls, 3 + 1);
      expect(jsonDecode(cache.readAsStringSync()), isA<Map>());
    });

    test('a cache that misses figures gets only those embedded', () async {
      cache.writeAsStringSync(jsonEncode({
        'libraryVersion': '1',
        'modelId': 'fake-1',
        'vectors': {
          'F0': [1, 0, 0, 0],
        },
      }));
      final e = FakeEmbedder();
      await make(e).findSimilar(Uint8List.fromList([0]));
      // F1 and F2, plus the photo. F0 is reused.
      expect(e.imageCalls, 2 + 1);
      final json = jsonDecode(cache.readAsStringSync()) as Map;
      expect((json['vectors'] as Map).keys, unorderedEquals(['F0', 'F1', 'F2']));
    });

    test('a cached vector of the wrong length is rebuilt, not a permanent '
        'failure', () async {
      cache.writeAsStringSync(jsonEncode({
        'libraryVersion': '1',
        'modelId': 'fake-1',
        'vectors': {
          'F0': [1, 0, 0, 0],
          'F1': [0, 1],
          'F2': [0, 0, 1, 0],
        },
      }));
      final i = make(FakeEmbedder());
      expect(await i.isPrepared(), isFalse);
      final e = FakeEmbedder();
      final r = await make(e).findSimilar(Uint8List.fromList([1]));
      expect(r.first.figureId, 'F1');
      expect(r.first.score, closeTo(1, 1e-12));
      // Only F1 is embedded again, plus the photo.
      expect(e.imageCalls, 1 + 1);
      final json = jsonDecode(cache.readAsStringSync()) as Map;
      expect((json['vectors'] as Map)['F1'], hasLength(4));
      expect(await make(FakeEmbedder()).isPrepared(), isTrue);
    });

    test('cached vectors of another length than the model gives are '
        'embedded anew', () async {
      cache.writeAsStringSync(jsonEncode({
        'libraryVersion': '1',
        'modelId': 'fake-1',
        'vectors': {
          'F0': [1, 0],
          'F1': [0, 1],
          'F2': [1, 1],
        },
      }));
      final e = FakeEmbedder();
      final r = await make(e).findSimilar(Uint8List.fromList([2]));
      expect(r.first.figureId, 'F2');
      expect(e.imageCalls, 3 + 1);
    });

    test('a missing figure whose fresh vector has another length re-embeds '
        'the cached ones too', () async {
      cache.writeAsStringSync(jsonEncode({
        'libraryVersion': '1',
        'modelId': 'fake-1',
        'vectors': {
          'F0': [1, 0],
          'F1': [0, 1],
        },
      }));
      final e = FakeEmbedder();
      final i = make(e);
      await i.prepare();
      expect(e.imageCalls, 3);
      final json = jsonDecode(cache.readAsStringSync()) as Map;
      for (final v in (json['vectors'] as Map).values) {
        expect(v, hasLength(4));
      }
      expect((await i.findSimilar(Uint8List.fromList([0]))).first.figureId,
          'F0');
    });
  });

  group('missing model', () {
    test('a failed build is not cached and the next try embeds all',
        () async {
      final e = FingerprintEmbedder(available: false);
      final index =
          FigureIndex(source: FakeSource(), embedder: e, cacheFile: cache);
      expect(await index.isAvailable(), isFalse);
      await expectLater(
          index.findSimilar(Uint8List.fromList([1])), throwsStateError);
      expect(cache.existsSync(), isFalse);
      e.available = true;
      final r = await index.findSimilar(Uint8List.fromList([1]));
      expect(r, hasLength(3));
      expect(index.embeddedCount, 3);
    });

    test('a figure image that fails to load fails the build, and the '
        'figures done so far are kept', () async {
      final index = FigureIndex(
        source: _OneBadSource(),
        embedder: FakeEmbedder(),
        cacheFile: cache,
      );
      await expectLater(
          index.findSimilar(Uint8List.fromList([0])), throwsA(anything));
      expect(await index.isPrepared(), isFalse);
      final json = jsonDecode(cache.readAsStringSync()) as Map;
      expect((json['vectors'] as Map).keys, unorderedEquals(['F0', 'F1']));
    });
  });
}

class _OneBadSource extends FakeSource {
  @override
  Future<Uint8List> imageBytes(FigureRecord f) async {
    if (f.id == 'F2') throw StateError('Unable to load asset');
    return super.imageBytes(f);
  }
}
