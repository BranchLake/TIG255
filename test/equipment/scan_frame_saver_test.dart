import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shelter/equipment/equipment_controller.dart';
import 'package:shelter/equipment/equipment_pickers.dart';
import 'package:shelter/equipment/scan_frame_saver.dart';
import 'package:shelter/storage/storage.dart';

class _NoPickers implements EquipmentPickers {
  @override
  Future<Uint8List?> pickPhoto(PhotoSource s) async => Uint8List.fromList([7]);
  @override
  Future<PickedFile?> pickDocument() async => null;
}

bool _has(Uint8List b, List<int> n) {
  for (var i = 0; i + n.length <= b.length; i++) {
    var ok = true;
    for (var j = 0; j < n.length && ok; j++) {
      ok = b[i + j] == n[j];
    }
    if (ok) return true;
  }
  return false;
}

/// A JPEG with real EXIF (GPS) and an XMP segment.
Uint8List _jpegWithMetadata() {
  final image = img.Image(width: 8, height: 6);
  image.exif.gpsIfd.gpsLatitude = 59.3293;
  image.exif.gpsIfd.gpsLatitudeRef = 'N';
  final jpeg = img.encodeJpg(image);
  final xmp =
      'http://ns.adobe.com/xap/1.0/\u0000<x:xmpmeta>SECRET</x:xmpmeta>'.codeUnits;
  final len = xmp.length + 2;
  return Uint8List.fromList([
    ...jpeg.sublist(0, 2), 0xFF, 0xE1, len >> 8, len & 0xFF, ...xmp,
    ...jpeg.sublist(2),
  ]);
}

class _Env {
  _Env({bool realSanitize = false}) {
    dir = Directory.systemTemp.createTempSync('scan_saver');
    controller = EquipmentController(
      media: db.media,
      documents: db.documents,
      pickers: _NoPickers(),
      directory: Directory('${dir.path}/equipment'),
      sanitize: realSanitize ? null : _fakeSanitize,
    );
    saver = ScanFrameSaver(controller);
  }

  final db = ShelterDatabase.openInMemory();
  late final Directory dir;
  late final EquipmentController controller;
  late final ScanFrameSaver saver;

  /// Bytes starting with 0 are "unreadable".
  static Future<Uint8List> _fakeSanitize(Uint8List b) async {
    if (b.isEmpty || b.first == 0) throw const FormatException('bad');
    return b;
  }

  void dispose() {
    controller.dispose();
    db.close();
    dir.deleteSync(recursive: true);
  }
}

var _t = DateTime.utc(2026, 12, 1);

ScanFrameToSave _frame(
  String item,
  double score, {
  List<String> steps = const [],
  List<int> bytes = const [1, 2, 3],
  String label = 'Ventilationsaggregat',
}) {
  _t = _t.add(const Duration(seconds: 1));
  return ScanFrameToSave(
    itemId: item,
    itemLabel: label,
    stepIds: steps,
    bytes: Uint8List.fromList(bytes),
    score: score,
    capturedAt: _t,
  );
}

List<double> _scores(EquipmentController c, String item) => [
      for (final p in c.photos)
        if (ScanPhotoInfo.of(p) case final i? when i.itemId == item) i.score,
    ]..sort();

void main() {
  test('stores a frame as an own photo, linked to the first step', () async {
    final env = _Env();
    final r = await env.saver.saveScan([
      _frame('ventilationsaggregat', 0.8, steps: ['SR15:7:41', 'SR15:7:42']),
      _frame('skyddsdorr', 0.5, steps: [], label: 'Skyddsdörr'),
    ]);
    expect(r.saved, 2);
    expect(r.skipped, 0);
    expect(r.errors, isEmpty);
    final photos = env.controller.photos;
    expect(photos, hasLength(2));
    final vent = photos.firstWhere((p) => p.label == 'Skanning: Ventilationsaggregat');
    expect(vent.kind, MediaKind.photo);
    expect(vent.stepId, 'SR15:7:41');
    expect(vent.filePath.startsWith(env.controller.directory.path), isTrue);
    expect(File(vent.filePath).existsSync(), isTrue);
    final door = photos.firstWhere((p) => p.label == 'Skanning: Skyddsdörr');
    expect(door.stepId, isNull);
    expect(env.controller.unassignedPhotos.single.id, door.id);
    expect(photos.every((p) => p.isScanPhoto), isTrue);
    expect(vent.source, MediaRef.scanSource);
    // The tag survives a fresh read, a rename and a relink.
    env.controller.renamePhoto(vent, 'Mitt namn');
    env.controller.linkPhoto(
        env.controller.photos.firstWhere((p) => p.id == vent.id), null);
    expect(env.db.media.list().every((p) => p.source == 'scan'), isTrue);
    final info = ScanPhotoInfo.of(vent)!;
    expect(info.itemId, 'ventilationsaggregat');
    expect(info.score, closeTo(0.8, 1e-6));
    expect(r.savedPhotos.map((p) => p.id), containsAll([vent.id, door.id]));
    env.dispose();
  });

  test('at most 2 frames per item per scan, best kept', () async {
    final env = _Env();
    final r = await env.saver.saveScan([
      _frame('filter', 0.2),
      _frame('filter', 0.9),
      _frame('filter', 0.5),
      _frame('filter', 0.7),
    ]);
    expect(r.saved, 2);
    expect(r.skipped, 2);
    expect(_scores(env.controller, 'filter'), [0.7, 0.9]);
    env.dispose();
  });

  test('replaces weaker scan photos from an earlier scan', () async {
    final env = _Env();
    await env.saver.saveScan([_frame('filter', 0.3), _frame('filter', 0.6)]);
    final oldFiles = [for (final p in env.controller.photos) p.filePath];
    final r = await env.saver.saveScan([
      _frame('filter', 0.8),
      _frame('filter', 0.1),
      _frame('ventil', 0.4, label: 'Övertrycksventil'),
    ]);
    expect(r.saved, 2); // filter 0.8, ventil 0.4
    expect(r.skipped, 1); // filter 0.1
    expect(r.replaced, 1); // filter 0.3
    expect(_scores(env.controller, 'filter'), [0.6, 0.8]);
    expect(_scores(env.controller, 'ventil'), [0.4]);
    // The removed photo's file is gone too.
    final gone = oldFiles.where((f) => !File(f).existsSync());
    expect(gone, hasLength(1));
    env.dispose();
  });

  test('a weaker new scan keeps the older photos', () async {
    final env = _Env();
    await env.saver.saveScan([_frame('filter', 0.8), _frame('filter', 0.9)]);
    final before = [for (final p in env.controller.photos) p.id];
    final r = await env.saver.saveScan([_frame('filter', 0.5)]);
    expect(r.saved, 0);
    expect(r.skipped, 1);
    expect(r.replaced, 0);
    expect([for (final p in env.controller.photos) p.id], before);
    env.dispose();
  });

  test('photos added by hand are never removed or counted', () async {
    final env = _Env();
    await env.controller.addPhoto(PhotoSource.gallery);
    final hand = env.controller.photos.single;
    // Even a hand photo linked to the same step and named like a scan photo.
    env.controller.linkPhoto(hand, 'SR15:7:41');
    env.controller.renamePhoto(
        env.controller.photos.single, 'Skanning: Ventilationsaggregat');
    expect(ScanPhotoInfo.of(env.controller.photos.single), isNull);
    expect(env.controller.photos.single.isScanPhoto, isFalse);
    expect(env.controller.photos.single.source, isNull);

    for (final s in [0.1, 0.2, 0.3, 0.9, 0.95]) {
      await env.saver.saveScan(
          [_frame('ventilationsaggregat', s, steps: ['SR15:7:41'])]);
    }
    final photos = env.controller.photos;
    expect(photos.where((p) => p.id == hand.id), hasLength(1));
    expect(File(hand.filePath).existsSync(), isTrue);
    expect(_scores(env.controller, 'ventilationsaggregat'), [0.9, 0.95]);
    expect(photos, hasLength(3));
    expect(photos.where((p) => p.isScanPhoto), hasLength(2));
    env.dispose();
  });

  test('bad bytes and bad frames are reported, never thrown', () async {
    final env = _Env();
    await env.saver.saveScan([_frame('filter', 0.4), _frame('filter', 0.5)]);
    final r = await env.saver.saveScan([
      _frame('filter', 0.99, bytes: [0, 0]), // unreadable, best score
      _frame('filter', 0.7, bytes: []), // empty
      _frame('', 0.5), // no item id
      _frame('dorr', double.nan, label: 'Skyddsdörr'),
      _frame('filter', 0.6),
    ]);
    expect(r.saved, 1);
    expect(r.skipped, 0);
    expect(r.errors, hasLength(4));
    expect(r.errors.first.message,
        'Det gick inte att spara bilden av Ventilationsaggregat.');
    // The failed frames took no place: only the weakest old photo went.
    expect(r.replaced, 1);
    expect(_scores(env.controller, 'filter'), [0.5, 0.6]);
    // No stray files from the failed frames.
    final files = env.controller.directory.listSync();
    expect(files, hasLength(2));
    expect(env.controller.error, isNull);
    env.dispose();
  });

  test('an empty scan does nothing', () async {
    final env = _Env();
    final r = await env.saver.saveScan(const []);
    expect((r.saved, r.skipped, r.replaced), (0, 0, 0));
    expect(r.errors, isEmpty);
    env.dispose();
  });

  test('a closed database ends in errors, not an exception', () async {
    final env = _Env();
    env.db.close();
    final r = await env.saver.saveScan([_frame('filter', 0.5)]);
    expect(r.saved, 0);
    expect(r.errors, isNotEmpty);
    env.controller.dispose();
    env.dir.deleteSync(recursive: true);
  });

  test('scans run one after the other', () async {
    final env = _Env();
    final a = env.saver.saveScan([_frame('filter', 0.1), _frame('filter', 0.2)]);
    final b = env.saver.saveScan([_frame('filter', 0.3), _frame('filter', 0.4)]);
    await Future.wait([a, b]);
    expect(_scores(env.controller, 'filter'), [0.3, 0.4]);
    expect(env.controller.directory.listSync(), hasLength(2));
    env.dispose();
  });

  test('item ids with any characters round-trip through the file name', () {
    for (final id in ['a.b/c', 'övertrycksventil', 'x y-z_1', '1']) {
      final prefix = ScanPhotoInfo.fileNamePrefix(id, -0.25);
      final ref = MediaRef(
        id: 1,
        filePath: '/data/eq/${prefix}123-0.png',
        kind: MediaKind.photo,
        createdAt: DateTime.utc(2026),
        source: MediaRef.scanSource,
      );
      final info = ScanPhotoInfo.of(ref)!;
      expect(info.itemId, id);
      expect(info.score, -0.25);
    }
    expect(
      ScanPhotoInfo.of(MediaRef(
          id: 1,
          filePath: '/data/eq/1765000000-0.png',
          kind: MediaKind.photo,
          createdAt: DateTime.utc(2026))),
      isNull,
    );
  });

  test('the replace rule only touches photos tagged as scan photos',
      () async {
    final env = _Env();
    // An untagged row whose file name looks like a weak scan photo of the
    // same item: it counts as the user's own and must stay.
    final lookalike = File('${env.dir.path}/'
        '${ScanPhotoInfo.fileNamePrefix('filter', 0.01)}1-0.png')
      ..writeAsBytesSync([1]);
    env.db.media.add(filePath: lookalike.path, kind: MediaKind.photo);
    await env.saver.saveScan([_frame('filter', 0.2), _frame('filter', 0.3)]);
    final r = await env.saver.saveScan([_frame('filter', 0.9)]);
    expect(r.replaced, 1);
    final rows = env.db.media.list();
    expect(rows.where((p) => p.filePath == lookalike.path), hasLength(1));
    expect(rows.where((p) => p.filePath == lookalike.path).single.isScanPhoto,
        isFalse);
    expect(lookalike.existsSync(), isTrue);
    expect([for (final p in rows) if (p.isScanPhoto) ScanPhotoInfo.of(p)!.score]..sort(),
        [0.3, 0.9]);
    env.dispose();
  });

  testWidgets('metadata is stripped from a real JPEG frame', (tester) async {
    final env = _Env(realSanitize: true);
    final input = _jpegWithMetadata();
    expect(_has(input, 'Exif'.codeUnits), isTrue);
    expect(_has(input, 'SECRET'.codeUnits), isTrue);
    final r = await tester.runAsync(() => env.saver.saveScan(
        [_frame('filter', 0.5, bytes: input, label: 'Filter')]));
    expect(r!.saved, 1, reason: '${r.errors}');
    final out = File(env.controller.photos.single.filePath).readAsBytesSync();
    expect(out.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]); // PNG
    for (final needle in ['Exif', 'eXIf', 'GPS', 'xmp', 'SECRET']) {
      expect(_has(out, needle.codeUnits), isFalse, reason: needle);
    }
    env.dispose();
  });

  testWidgets('a BMP frame is stored as PNG', (tester) async {
    final env = _Env(realSanitize: true);
    final bmp = img.encodeBmp(img.Image(width: 12, height: 5));
    expect(String.fromCharCodes(bmp.sublist(0, 2)), 'BM');
    final r = await tester.runAsync(() =>
        env.saver.saveScan([_frame('dorr', 0.5, bytes: bmp, label: 'Skyddsdörr')]));
    expect(r!.saved, 1, reason: '${r.errors}');
    final path = env.controller.photos.single.filePath;
    expect(path.endsWith('.png'), isTrue);
    final out = File(path).readAsBytesSync();
    expect(out.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    final size = await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(out);
      final frame = await codec.getNextFrame();
      return (frame.image.width, frame.image.height);
    });
    expect(size, (12, 5));
    env.dispose();
  });

  testWidgets('real re-encoding rejects bad bytes without throwing',
      (tester) async {
    final env = _Env(realSanitize: true);
    final r = await tester.runAsync(() => env.saver.saveScan([
          _frame('filter', 0.5, bytes: [1, 2, 3, 4, 5], label: 'Filter'),
        ]));
    expect(r!.saved, 0);
    expect(r.errors.single.message, 'Det gick inte att spara bilden av Filter.');
    expect(env.controller.photos, isEmpty);
    env.dispose();
  });
}
