import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/vision/own_photo_index.dart';

import 'vision_fakes.dart';

/// Own photos whose bytes are `[n]` (axis n). Editable between calls.
class FakeOwnSource implements OwnPhotoSource {
  final photosById = <String, (int axis, String stamp)>{
    'a': (1, '100'),
    'b': (2, '100'),
  };

  @override
  List<OwnPhoto> photos() => [
        for (final e in photosById.entries)
          OwnPhoto(
              id: e.key,
              stamp: e.value.$2,
              label: 'Foto ${e.key}',
              stepId: e.key == 'a' ? 's1' : null,
              stepTitle: e.key == 'a' ? 'Ventil' : null),
      ];

  @override
  Future<Uint8List> bytes(OwnPhoto p) async =>
      Uint8List.fromList([photosById[p.id]!.$1]);
}

void main() {
  late Directory dir;
  late File cache;
  late FakeOwnSource source;
  late FakeEmbedder embedder;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('own');
    cache = File('${dir.path}/own.json');
    source = FakeOwnSource();
    embedder = FakeEmbedder();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  OwnPhotoIndex make() =>
      OwnPhotoIndex(source: source, embedder: embedder, cacheFile: cache);
  final query = Uint8List.fromList([1]);

  test('ranks own photos and carries label and linked step', () async {
    final r = await make().findSimilar(query);
    expect(r.map((m) => m.photo.id), ['a', 'b']);
    expect(r.first.photo.stepTitle, 'Ventil');
    expect(r.first.level.label, 'Stark likhet');
  });

  test('cached: a second index embeds no own photo again', () async {
    final first = make();
    await first.findSimilar(query);
    expect(first.embeddedCount, 2);
    final second = make();
    await second.findSimilar(query);
    expect(second.embeddedCount, 0);
  });

  test('a changed photo is embedded again, a removed one drops out', () async {
    await make().findSimilar(query);
    source.photosById['a'] = (3, '200'); // new picture, new mtime
    source.photosById.remove('b');
    final idx = make();
    final r = await idx.findSimilar(query);
    expect(idx.embeddedCount, 1);
    expect(r.map((m) => m.photo.id), ['a']);
    expect(cache.readAsStringSync(), isNot(contains('"b"')));
  });

  test('a new model id rebuilds the cache', () async {
    await make().findSimilar(query);
    embedder.modelId = 'fake-2';
    final idx = make();
    await idx.findSimilar(query);
    expect(idx.embeddedCount, 2);
  });
}
