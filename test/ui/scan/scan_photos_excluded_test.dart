import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/tools.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/equipment/equipment_controller.dart';
import 'package:shelter/equipment/equipment_pickers.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/vision/figure_index.dart';
import 'package:shelter/vision/find_similar_images_tool.dart';
import 'package:shelter/vision/own_photo_index.dart';

import '../../vision/vision_fakes.dart';

class _NoPickers implements EquipmentPickers {
  @override
  Future<Uint8List?> pickPhoto(PhotoSource s) async => null;
  @override
  Future<PickedFile?> pickDocument() async => null;
}

/// Records the bytes of every picture it embeds.
class _RecordingEmbedder extends FakeEmbedder {
  final embedded = <List<int>>[];

  @override
  Future<List<double>> embedImage(Uint8List b) {
    embedded.add(b.toList());
    return super.embedImage(b);
  }
}

/// Scan photos (tagged `source = 'scan'`) are the live scan's own: they must
/// never reach Kamerakoll's "Dina bilder" or Fråga's image search.
void main() {
  late Directory dir;
  late ShelterDatabase db;
  late EquipmentController controller;
  late MediaRef hand;
  late MediaRef scan;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('scan_excluded');
    db = ShelterDatabase.openInMemory();
    controller = EquipmentController(
      media: db.media,
      documents: db.documents,
      pickers: _NoPickers(),
      directory: Directory('${dir.path}/equipment'),
      steps: const [StepOption('s1', 'Ventilation')],
      sanitize: (b) async => b,
    );
    // [n] embeds along axis n. The queries below look exactly like the scan
    // photo, so it would be the best match if it were let through.
    hand = await controller.addPhotoBytes(Uint8List.fromList([1]),
        label: 'Mitt foto', stepId: 's1');
    scan = await controller.addPhotoBytes(Uint8List.fromList([2]),
        label: 'Skanning: Skyddsfilter',
        stepId: 's1',
        source: MediaRef.scanSource,
        fileNamePrefix: 'scan.ZmlsdGVy.900000.');
  });

  tearDown(() {
    controller.dispose();
    db.close();
    dir.deleteSync(recursive: true);
  });

  test('both photos are in Dokument; only the hand-added one is an own photo',
      () {
    expect(controller.photos.map((p) => p.id), containsAll([hand.id, scan.id]));
    expect(scan.isScanPhoto, isTrue);
    expect(hand.isScanPhoto, isFalse);
    final own = EquipmentOwnPhotoSource(() => controller).photos();
    expect(own.map((p) => p.id), ['${hand.id}']);
  });

  test('Kamerakoll\'s own-photo matching never embeds or returns a scan photo',
      () async {
    final embedder = _RecordingEmbedder();
    final index = OwnPhotoIndex(
      source: EquipmentOwnPhotoSource(() => controller),
      embedder: embedder,
      cacheFile: File('${dir.path}/own.json'),
    );
    // A query exactly like the scan photo ([2]).
    final byPhoto = await index.findSimilar(Uint8List.fromList([2]), topK: 5);
    final byVector = await index.rankVector([0, 0, 1, 0], topK: null);
    for (final r in [byPhoto, byVector]) {
      expect(r.map((m) => m.photo.id), ['${hand.id}']);
    }
    // The query, and the hand-added photo once (then cached).
    expect(embedder.embedded, [
      [2],
      [1],
    ]);
    expect(File('${dir.path}/own.json').readAsStringSync(),
        isNot(contains('"${scan.id}"')));
  });

  test('Fråga\'s find_similar_images only returns library figures', () async {
    final figures = FigureIndex(
      source: FakeSource(),
      embedder: FakeEmbedder(),
      cacheFile: File('${dir.path}/figures.json'),
    );
    final out = await FindSimilarImagesTool(figures).run(
      {'topK': 5},
      RetrievalLedger(photos: [AskPhoto(bytes: Uint8List.fromList([2]))]),
    );
    final ids = [for (final m in out['matches'] as List) (m as Map)['figureId']];
    expect(ids, isNotEmpty);
    expect(ids.toSet().difference({'F0', 'F1', 'F2'}), isEmpty);
    expect('$out', isNot(contains(scan.filePath)));
    expect('$out', isNot(contains('Skanning')));
  });
}
