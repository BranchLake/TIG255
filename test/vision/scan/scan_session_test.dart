import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/vision/figure_index.dart';
import 'package:shelter/vision/match_level.dart';
import 'package:shelter/vision/own_photo_index.dart';
import 'package:shelter/vision/scan/equipment_catalog.dart';
import 'package:shelter/vision/scan/frame_encoder.dart';
import 'package:shelter/vision/scan/frame_quality.dart';
import 'package:shelter/vision/scan/scan_frame.dart';
import 'package:shelter/vision/scan/scan_session.dart';

import '../vision_fakes.dart';
import 'scan_test_frames.dart';

/// Bytes are the vector itself: `[0, 0, 0, 100]` embeds to that.
class VectorEmbedder extends FakeEmbedder {
  Completer<void>? gate;
  Object? failWith;
  int frameCalls = 0;

  @override
  Future<List<double>> embedImage(Uint8List b) async {
    // A frame from the fake encoder ends in 77, which is not part of its
    // vector.
    final isFrame = b[3] == 77;
    if (isFrame) {
      frameCalls++;
      await gate?.future;
      if (failWith case final e?) throw e;
    }
    return [b[0], b[1], b[2], isFrame ? 0 : b[3]]
        .map((x) => x.toDouble())
        .toList();
  }
}

/// Figures F0–F2 along axes 0–2 (items A–C); F3 along axis 3 is in a
/// section no item has.
class AxisSource implements FigureSource {
  @override
  String get libraryVersion => '1';

  static const records = [
    FigureRecord(id: 'F0', label: 'Figur A', sectionId: 'S:a', assetPath: 'a'),
    FigureRecord(id: 'F1', label: 'Figur B', sectionId: 'S:b', assetPath: 'b'),
    FigureRecord(id: 'F2', label: 'Figur C', sectionId: 'S:c', assetPath: 'c'),
    FigureRecord(id: 'F3', label: 'Figur X', sectionId: 'S:x', assetPath: 'x'),
  ];

  @override
  Future<List<FigureRecord>> figures() async => records;

  @override
  Future<Uint8List> imageBytes(FigureRecord f) async {
    final v = Uint8List(4);
    v[records.indexOf(f)] = 100;
    return v;
  }
}

const testCatalog = [
  ScanItem(id: 'a', svName: 'Sak A', enName: 'Thing A', sectionIds: ['S:a'], stepIds: ['st.a']),
  ScanItem(id: 'b', svName: 'Sak B', enName: 'Thing B', sectionIds: ['S:b'], stepIds: ['st.bc']),
  ScanItem(id: 'c', svName: 'Sak C', enName: 'Thing C', sectionIds: ['S:c'], stepIds: ['st.bc']),
];

/// One own photo along axis 3, with a label and a step.
class OneOwnPhoto implements OwnPhotoSource {
  OneOwnPhoto({this.label, this.stepId});
  final String? label;
  final String? stepId;

  @override
  List<OwnPhoto> photos() =>
      [OwnPhoto(id: 'p1', stamp: '1', label: label, stepId: stepId)];

  @override
  Future<Uint8List> bytes(OwnPhoto p) async => Uint8List.fromList([0, 0, 0, 100]);
}

class ControlledSource implements FrameSource {
  final controller = StreamController<ScanFrame>();
  int listens = 0;

  @override
  Stream<ScanFrame> frames() {
    listens++;
    return controller.stream;
  }

  void add(ScanFrame f) => controller.add(f);
}

void main() {
  late Directory dir;
  late VectorEmbedder embedder;
  late FigureIndex figures;
  late ControlledSource source;
  final vectors = Expando<List<int>>();
  var seed = 0;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('scan');
    embedder = VectorEmbedder();
    figures = FigureIndex(
        source: AxisSource(), embedder: embedder, cacheFile: File('${dir.path}/f.json'));
    await figures.prepare();
    source = ControlledSource();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  /// A sharp new view that embeds to [v] (three axes).
  ScanFrame view(List<int> v) {
    final f = sharpFrame(++seed);
    vectors[f] = v;
    return f;
  }

  Future<EncodedFrame> fakeEncode(ScanFrame f) async {
    final v = vectors[f] ?? [0, 0, 0];
    return EncodedFrame(
        bytes: Uint8List.fromList([...v, 77]), width: 640, height: 480);
  }

  ScanSession make({OwnPhotoIndex? own}) => ScanSession(
        source: source,
        figures: figures,
        ownPhotos: own,
        catalog: testCatalog,
        encode: fakeEncode,
      );

  Future<void> settle() => pumpEventQueue(times: 40);

  test('one strong frame finds its item; top 3 best first with Likhet %',
      () async {
    final s = make()..start();
    source.add(view([90, 30, 10]));
    await settle();
    final st = s.state.value;
    expect(st.counts.embedded, 1);
    expect([for (final g in st.top3) g.item.id], ['a', 'b', 'c']);
    expect([for (final g in st.top3) g.percent], [94, 31, 10]);
    expect(st.top3.first.level, MatchLevel.strong);
    expect(st.top3.first.evidence.figureId, 'F0');
    expect(st.top3.first.evidence.figureLabel, 'Figur A');
    expect(st.coverage.keys, ['a']);
    expect(st.coverage['a']!.bestPercent, 94);
    expect(st.bestFrames['a'], hasLength(1));
    await s.dispose();
  });

  test('two frames at "Viss likhet" that agree find the item; one does not',
      () async {
    final s = make()..start();
    source.add(view([70, 60, 40]));
    await settle();
    expect(s.state.value.top3.first.level, MatchLevel.some);
    expect(s.state.value.coverage, isEmpty);
    source.add(view([70, 55, 45]));
    await settle();
    expect(s.state.value.coverage.keys, ['a']);
    await s.dispose();
  });

  test('"Viss likhet" frames that disagree find nothing', () async {
    final s = make()..start();
    source.add(view([70, 60, 40]));
    await settle();
    source.add(view([55, 70, 40]));
    await settle();
    expect(s.state.value.counts.embedded, 2);
    expect(s.state.value.coverage, isEmpty);
    expect(s.state.value.bestFrames.keys, unorderedEquals(['a', 'b']));
    await s.dispose();
  });

  test('weak frames find nothing and keep no frame', () async {
    // Mostly along axis 3, where no item has a figure.
    final s = ScanSession(
      source: source,
      figures: figures,
      catalog: testCatalog,
      encode: (_) async => EncodedFrame(
          bytes: Uint8List.fromList([10, 10, 10, 90]), width: 1, height: 1),
    )..start();
    source.add(sharpFrame(++seed));
    await settle();
    expect(s.state.value.counts.embedded, 1);
    expect(s.state.value.top3.first.level, MatchLevel.weak);
    expect(s.state.value.coverage, isEmpty);
    expect(s.state.value.bestFrames, isEmpty);
    await s.dispose();
  });

  test('dark, blurry and repeated frames coach and are not embedded',
      () async {
    final s = make()..start();
    source.add(darkFrame(1));
    await settle();
    expect(s.state.value.lastRejection, FrameRejection.tooDark);
    source.add(blurryFrame());
    await settle();
    expect(s.state.value.lastRejection, FrameRejection.blurry);
    final f = view([90, 30, 10]);
    source.add(f);
    await settle();
    expect(s.state.value.lastRejection, isNull);
    final again = sharpFrame(seed); // the same view
    vectors[again] = [90, 30, 10];
    source.add(again);
    await settle();
    final st = s.state.value;
    expect(st.lastRejection, FrameRejection.duplicate);
    expect(st.counts.received, 4);
    expect(st.counts.tooDark, 1);
    expect(st.counts.blurry, 1);
    expect(st.counts.duplicate, 1);
    expect(st.counts.embedded, 1);
    expect(embedder.frameCalls, 1);
    await s.dispose();
  });

  test('one embedding in flight: frames meanwhile are dropped', () async {
    embedder.gate = Completer();
    final s = make()..start();
    source
      ..add(view([90, 30, 10]))
      ..add(view([30, 90, 10]))
      ..add(view([10, 30, 90]));
    await settle();
    expect(embedder.frameCalls, 1);
    expect(s.state.value.counts.droppedBusy, 2);
    embedder.gate!.complete();
    await settle();
    expect(s.state.value.counts.embedded, 1);
    source.add(view([30, 90, 10]));
    await settle();
    expect(embedder.frameCalls, 2);
    expect(s.state.value.counts.embedded, 2);
    await s.dispose();
  });

  test('bestFrames keeps the two best frames per item', () async {
    final s = make()..start();
    for (final v in [
      [90, 30, 10],
      [70, 60, 40],
      [80, 40, 10],
    ]) {
      source.add(view(v));
      await settle();
    }
    final shots = s.state.value.bestFrames['a']!;
    expect([for (final x in shots) x.percent], [94, 89]);
    await s.dispose();
  });

  test('an own photo labelled with an item counts for that item', () async {
    final own = OwnPhotoIndex(
        source: OneOwnPhoto(label: 'Sak B'),
        embedder: embedder,
        cacheFile: File('${dir.path}/o.json'));
    // An own photo, and a frame that looks like it.
    final s2 = ScanSession(
      source: source2(),
      figures: figures,
      ownPhotos: own,
      catalog: testCatalog,
      encode: (_) async => EncodedFrame(
          bytes: Uint8List.fromList([10, 0, 0, 90]), width: 1, height: 1),
    )..start();
    _lastSource!.add(sharpFrame(++seed));
    await settle();
    final top = s2.state.value.top3.first;
    expect(top.item.id, 'b');
    expect(top.evidence.ownPhotoId, 'p1');
    expect(top.evidence.figureId, isNull);
    expect(s2.state.value.coverage.keys, ['b']);
    await s2.dispose();
  });

  test('an own photo of a step with two items counts for neither', () async {
    final own = OwnPhotoIndex(
        source: OneOwnPhoto(stepId: 'st.bc'),
        embedder: embedder,
        cacheFile: File('${dir.path}/o2.json'));
    final s = ScanSession(
      source: source2(),
      figures: figures,
      ownPhotos: own,
      catalog: testCatalog,
      encode: (_) async => EncodedFrame(
          bytes: Uint8List.fromList([10, 0, 0, 90]), width: 1, height: 1),
    )..start();
    _lastSource!.add(sharpFrame(++seed));
    await settle();
    expect(s.state.value.top3.first.evidence.ownPhotoId, isNull);
    expect(s.state.value.coverage, isEmpty);
    await s.dispose();
  });

  test('an embedder error becomes state; three in a row stop the scan',
      () async {
    embedder.failWith = StateError('model gone');
    final s = make()..start();
    source.add(view([90, 30, 10]));
    await settle();
    expect(s.state.value.error, isNotNull);
    expect(s.state.value.error, contains('kunde inte jämföras'));
    expect(s.state.value.isRunning, isTrue);
    source.add(view([30, 90, 10]));
    await settle();
    source.add(view([10, 30, 90]));
    await settle();
    expect(s.state.value.counts.failed, 3);
    expect(s.state.value.status, ScanStatus.failed);

    // Starting again works once the model is back.
    embedder.failWith = null;
    final again = ControlledSource();
    final s2 = ScanSession(
        source: again, figures: figures, catalog: testCatalog, encode: fakeEncode)
      ..start();
    again.add(view([90, 30, 10]));
    await settle();
    expect(s2.state.value.error, isNull);
    expect(s2.state.value.counts.embedded, 1);
    await s.dispose();
    await s2.dispose();
  });

  test('a stream error becomes state, not an exception', () async {
    final s = make()..start();
    source.controller.addError(Exception('camera closed'));
    await settle();
    expect(s.state.value.error, isNotNull);
    await s.dispose();
  });

  test('stop ends the frames and keeps the results; dispose is safe', () async {
    final s = make()..start();
    source.add(view([90, 30, 10]));
    await settle();
    await s.stop();
    expect(s.state.value.status, ScanStatus.stopped);
    expect(s.state.value.coverage.keys, ['a']); // results stay
    await s.dispose();
    await s.dispose();
    s.start(); // does nothing after dispose
    await s.stop();
  });

  test('similarityPercent: the cosine as a whole percentage', () {
    expect(similarityPercent(0.754), 75);
    expect(similarityPercent(0.755), 76);
    expect(similarityPercent(1), 100);
    expect(similarityPercent(-0.3), 0);
    expect(similarityPercent(strongMatchThreshold), 75);
    expect(similarityPercent(someMatchThreshold), 55);
  });
}

ControlledSource? _lastSource;
ControlledSource source2() => _lastSource = ControlledSource();
