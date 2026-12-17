import 'dart:typed_data';

import 'package:shelter/vision/figure_index.dart';
import 'package:shelter/vision/image_embedder.dart';

/// Image bytes `[n]` embed to a unit vector along axis n; `[n, m]` mixes
/// axes n and m equally. Texts embed along axis 0.
class FakeEmbedder implements ImageEmbedder {
  FakeEmbedder({this.available = true, this.modelId = 'fake-1'});

  bool available;
  @override
  String modelId;
  int imageCalls = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<List<double>> embedImage(Uint8List b) async {
    imageCalls++;
    final v = List<double>.filled(4, 0);
    for (final i in b) {
      v[i] = 1;
    }
    return v;
  }

  @override
  Future<List<double>> embedText(String text) async => [1, 0, 0, 0];
}

/// Throws `'stopped'` on image call number [failAt] (1-based), if set.
class FailingEmbedder extends FakeEmbedder {
  FailingEmbedder({this.failAt});

  int? failAt;

  @override
  Future<List<double>> embedImage(Uint8List b) async {
    if (imageCalls + 1 == failAt) {
      imageCalls++;
      throw 'stopped';
    }
    return super.embedImage(b);
  }
}

class FakeSource implements FigureSource {
  FakeSource({this.libraryVersion = '1'});

  @override
  String libraryVersion;

  static const records = [
    FigureRecord(id: 'F0', label: 'Figur 1', sectionId: 'S:a', assetPath: 'x0', caption: 'Dörr'),
    FigureRecord(id: 'F1', label: 'Figur 2', sectionId: 'S:b', assetPath: 'x1', caption: 'Ventil'),
    FigureRecord(id: 'F2', label: 'Figur 3', sectionId: 'S:c', assetPath: 'x2'),
  ];

  @override
  Future<List<FigureRecord>> figures() async => records;

  @override
  Future<Uint8List> imageBytes(FigureRecord f) async =>
      Uint8List.fromList([int.parse(f.id.substring(1))]);
}

/// Embeds any bytes to some 4-d vector: stable, but not meaningful.
class HashEmbedder extends FakeEmbedder {
  HashEmbedder({super.available});

  @override
  Future<List<double>> embedImage(Uint8List b) async {
    final v = List<double>.filled(4, 0.1);
    for (var i = 0; i < b.length; i += 7) {
      v[i % 4] += b[i];
    }
    return v;
  }
}
