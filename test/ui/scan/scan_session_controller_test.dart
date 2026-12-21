import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show AppLifecycleState;
import 'package:shelter/equipment/scan_frame_saver.dart';
import 'package:shelter/ui/camera/camera_check_page.dart'
    show InstallableEmbedder;
import 'package:shelter/ui/scan/scan_camera_view.dart';
import 'package:shelter/ui/scan/scan_frame.dart' as ui;
import 'package:shelter/ui/scan/scan_session_controller.dart';
import 'package:shelter/ui/scan/scan_view_state.dart';
import 'package:shelter/vision/figure_index.dart';
import 'package:shelter/vision/scan/equipment_catalog.dart';
import 'package:shelter/vision/scan/frame_encoder.dart';
import 'package:shelter/vision/scan/scan_frame.dart' as engine;

import '../../vision/scan/scan_session_test.dart'
    show AxisSource, VectorEmbedder, testCatalog;
import '../../vision/scan/scan_test_frames.dart';

/// The live camera, without a camera: frames are pushed by the test.
class FakeCamera implements ScanCameraControls {
  final _frames = StreamController<ui.ScanFrame>.broadcast();
  final calls = <String>[];
  ScanCameraException? openError;
  bool hasTorch = true;
  bool streaming = false;
  bool disposed = false;

  void push(ui.ScanFrame f) {
    if (streaming) _frames.add(f);
  }

  @override
  Stream<ui.ScanFrame> get frames => _frames.stream;

  @override
  Future<void> open() async {
    calls.add('open');
    if (openError case final e?) throw e;
  }

  @override
  Future<void> startFrames() async {
    calls.add('startFrames');
    streaming = true;
  }

  @override
  Future<void> stopFrames() async {
    calls.add('stopFrames');
    streaming = false;
  }

  @override
  Future<bool> setTorch(bool on) async {
    calls.add('torch $on');
    return on && hasTorch;
  }

  @override
  Future<void> close() async {
    calls.add('close');
    streaming = false;
  }

  @override
  void dispose() {
    disposed = true;
    _frames.close();
  }
}

/// [VectorEmbedder] whose model must be downloaded first.
class InstallableVectorEmbedder extends VectorEmbedder
    implements InstallableEmbedder {
  InstallableVectorEmbedder() {
    available = false;
  }

  Object? installError;
  int installs = 0;

  @override
  int get downloadBytes => 300000000;

  @override
  Future<bool> isSupported() async => true;

  @override
  Future<void> install(void Function(int percent) onProgress) async {
    installs++;
    onProgress(40);
    if (installError case final e?) throw e;
    onProgress(100);
    available = true;
  }
}

/// Records what it is asked to save; [gate] holds the answer back.
class FakeSaver {
  final calls = <List<ScanFrameToSave>>[];
  Completer<void>? gate;
  ScanSaveResult Function(List<ScanFrameToSave>)? answer;
  Object? throwWith;

  Future<ScanSaveResult> call(List<ScanFrameToSave> frames) async {
    calls.add(frames);
    await gate?.future;
    if (throwWith case final e?) throw e;
    return answer?.call(frames) ?? ScanSaveResult(saved: frames.length);
  }
}

void main() {
  // The controller watches the app's lifecycle.
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late VectorEmbedder embedder;
  late FigureIndex figures;
  late FakeCamera camera;
  late FakeSaver saver;
  final vectors = Expando<List<int>>();
  var seed = 0;
  final rotations = <int>[];
  final at = DateTime.utc(2026, 12, 20, 10);

  FigureIndex index(VectorEmbedder e) => FigureIndex(
      source: AxisSource(),
      embedder: e,
      cacheFile: File('${dir.path}/f.json'));

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('scan_ctrl');
    embedder = VectorEmbedder();
    figures = index(embedder);
    camera = FakeCamera();
    saver = FakeSaver();
    rotations.clear();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  /// A sharp new view, as the camera gives it, that embeds to [v].
  ui.ScanFrame view(List<int> v, {bool dark = false}) {
    final f = dark ? darkFrame(++seed) : sharpFrame(++seed);
    final plane = f.planes.single;
    vectors[plane.bytes] = v;
    return ui.ScanFrame(
      planes: [
        ui.ScanFramePlane(bytes: plane.bytes, bytesPerRow: plane.bytesPerRow),
      ],
      width: f.width,
      height: f.height,
      rotationDegrees: 90,
    );
  }

  Future<EncodedFrame> fakeEncode(engine.ScanFrame f) async {
    rotations.add(f.rotation);
    final v = vectors[f.planes.first.bytes] ?? [0, 0, 0];
    return EncodedFrame(
        bytes: Uint8List.fromList([...v, 77]), width: 480, height: 640);
  }

  ScanSessionController make({
    FigureIndex? figs,
    bool withSaver = true,
  }) =>
      ScanSessionController(
        camera: camera,
        figures: figs ?? figures,
        saveFrames: withSaver ? saver.call : null,
        catalog: testCatalog,
        encode: fakeEncode,
        clock: () => at,
      );

  Future<void> settle() => pumpEventQueue(times: 40);

  Future<ScanSessionController> scanning() async {
    await figures.prepare();
    final c = make();
    await c.requestPermission();
    expect(c.state.value.phase, ScanPhase.ready);
    await c.start();
    expect(c.state.value.phase, ScanPhase.scanning);
    return c;
  }

  group('frames', () {
    test('a one-plane NV21 frame becomes the engine\'s, with its rotation', () {
      final bytes = Uint8List(6 * 4 * 3 ~/ 2);
      final f = toEngineFrame(ui.ScanFrame(
        planes: [ui.ScanFramePlane(bytes: bytes, bytesPerRow: 6)],
        width: 6,
        height: 4,
        rotationDegrees: 270,
      ));
      expect(f.format, engine.FramePixelFormat.nv21);
      expect(f.planes.single.bytes, same(bytes));
      expect(f.planes.single.bytesPerRow, 6);
      expect(f.planes.single.bytesPerPixel, 1);
      expect((f.width, f.height, f.rotation), (6, 4, 270));
    });

    test('three planes are YUV420 with their pixel strides', () {
      ui.ScanFramePlane p(int n, int? px) =>
          ui.ScanFramePlane(bytes: Uint8List(n), bytesPerRow: 8, bytesPerPixel: px);
      final f = toEngineFrame(ui.ScanFrame(
        planes: [p(32, 1), p(16, 2), p(16, 2)],
        width: 8,
        height: 4,
        rotationDegrees: 0,
      ));
      expect(f.format, engine.FramePixelFormat.yuv420);
      expect(f.planes.map((p) => p.bytesPerPixel), [1, 2, 2]);
    });
  });

  group('setup', () {
    test('without a figure index it is unsupported from the start; '
        'the camera is never asked for', () async {
      final c = ScanSessionController(camera: camera, figures: null);
      expect(c.state.value.phase, ScanPhase.unsupported);
      expect(c.state.value.message,
          'Skanningen stöds inte på den här enheten.');
      await c.requestPermission();
      expect(c.state.value.phase, ScanPhase.unsupported);
      expect(camera.calls, isEmpty);
      c.dispose();
      expect(camera.disposed, isTrue);
    });

    test('a model that cannot run here is unsupported before any permission',
        () async {
      embedder.available = false; // not an InstallableEmbedder
      final c = make();
      await settle();
      expect(c.state.value.phase, ScanPhase.unsupported);
      expect(c.state.value.message,
          'Skanningen stöds inte på den här enheten.');
      expect(camera.calls, isEmpty);
      // Even a tap on "Tillåt kameran" that raced the check asks nothing.
      await c.requestPermission();
      expect(c.state.value.phase, ScanPhase.unsupported);
      expect(camera.calls, isEmpty);
    });

    test('a phone that can download the model asks for the camera as usual',
        () async {
      final c = make(figs: index(InstallableVectorEmbedder()));
      await settle();
      expect(c.state.value.phase, ScanPhase.needsPermission);
      await figures.prepare();
      final ready = make();
      await settle();
      expect(ready.state.value.phase, ScanPhase.needsPermission);
    });

    test('a refused camera is permissionDenied; other problems are errors',
        () async {
      camera.openError =
          const ScanCameraException(ScanCameraProblem.permissionDenied);
      final c = make();
      await c.requestPermission();
      expect(c.state.value.phase, ScanPhase.permissionDenied);

      camera.openError = const ScanCameraException(ScanCameraProblem.noCamera);
      await c.requestPermission();
      expect(c.state.value.phase, ScanPhase.error);
      expect(c.state.value.message,
          'Telefonen har ingen kamera som appen kan använda.');

      camera.openError = const ScanCameraException(ScanCameraProblem.failed);
      await c.requestPermission();
      expect(c.state.value.message, 'Kameran kunde inte öppnas. Försök igen.');

      camera.openError = null;
      await c.requestPermission();
      expect(c.state.value.phase, ScanPhase.ready);
    });

    test('no model: asks for the camera, then offers the download; '
        'downloads, prepares the figures and opens the camera', () async {
      final e = InstallableVectorEmbedder();
      final c = make(figs: index(e));
      final phases = <ScanPhase>[];
      c.state.addListener(() => phases.add(c.state.value.phase));

      await c.requestPermission();
      expect(c.state.value.phase, ScanPhase.needsModel);
      expect(c.state.value.downloadBytes, 300000000);
      expect(c.state.value.message, isNull);
      // Permission asked first; no camera during the download.
      expect(camera.calls, ['open', 'close']);

      await c.installModel();
      expect(e.installs, 1);
      expect(c.state.value.phase, ScanPhase.ready);
      expect(phases, containsAllInOrder([
        ScanPhase.installing,
        ScanPhase.preparing,
        ScanPhase.ready,
      ]));
      expect(camera.calls.last, 'open');
      expect(c.state.value.coverage.map((i) => i.itemName),
          ['Sak A', 'Sak B', 'Sak C']);
      expect(c.state.value.coverage.any((i) => i.found), isFalse);
    });

    test('a failed download says why and can be tried again', () async {
      final e = InstallableVectorEmbedder()
        ..installError = const SocketException('Failed host lookup');
      final c = make(figs: index(e));
      await c.requestPermission();
      await c.installModel();
      expect(c.state.value.phase, ScanPhase.needsModel);
      expect(c.state.value.message,
          'Ingen internetanslutning. Anslut till wifi och försök igen.');
      e.installError = null;
      await c.installModel();
      expect(c.state.value.phase, ScanPhase.ready);
    });

    test('figures that cannot be prepared become a message', () async {
      // The figures' pictures cannot be read.
      final broken = FigureIndex(
          source: _BrokenSource(),
          embedder: embedder,
          cacheFile: File('${dir.path}/b.json'));
      final c = make(figs: broken);
      await c.requestPermission();
      expect(c.state.value.phase, ScanPhase.error);
      expect(c.state.value.message,
          'Bibliotekets bilder kunde inte förberedas. Försök igen.');
    });
  });

  group('scanning', () {
    test('maps the top guesses, coverage, coaching and thumbnails', () async {
      final c = await scanning();
      expect(camera.calls, containsAllInOrder(['open', 'startFrames']));
      expect(c.state.value.coaching, 'Visa sak a och sak b');
      expect(c.state.value.top3, isEmpty);

      camera.push(view([100, 60, 10]));
      await settle();
      var s = c.state.value;
      expect(s.phase, ScanPhase.scanning);
      expect(rotations, [90]);
      expect(s.top3.map((g) => g.itemName), ['Sak A', 'Sak B', 'Sak C']);
      expect(s.top3.first.percent, 85);
      expect(s.top3.first.percent, greaterThan(s.top3[1].percent));
      // The thumbnail is the matched library figure (F0, item A).
      expect(s.top3.first.figureThumb,
          await AxisSource().imageBytes(AxisSource.records[0]));
      expect(s.coverage,
          const [
            ScanCoverageItem(itemName: 'Sak A', found: true),
            ScanCoverageItem(itemName: 'Sak B', found: false),
            ScanCoverageItem(itemName: 'Sak C', found: false),
          ]);
      expect(s.coaching, 'Visa sak b och sak c');
      expect(s.checking, isFalse);

      camera.push(view([0, 0, 0], dark: true));
      await settle();
      expect(c.state.value.coaching, 'För mörkt. Tänd ficklampan.');

      camera.push(view([0, 100, 0]));
      await settle();
      s = c.state.value;
      expect(s.top3.first.itemName, 'Sak B');
      expect(s.coaching, 'Visa sak c');
    });

    test('shows "checking" while a frame is compared', () async {
      final c = await scanning();
      embedder.gate = Completer();
      camera.push(view([100, 0, 0]));
      await settle();
      expect(c.state.value.checking, isTrue);
      embedder.gate!.complete();
      await settle();
      expect(c.state.value.checking, isFalse);
    });

    test('a failed frame coaches; three in a row become an error', () async {
      final c = await scanning();
      embedder.failWith = StateError('boom');
      camera.push(view([100, 0, 0]));
      await settle();
      expect(c.state.value.phase, ScanPhase.scanning);
      expect(c.state.value.coaching,
          'Bilden kunde inte jämföras med biblioteket.');
      camera.push(view([0, 100, 0]));
      await settle();
      camera.push(view([0, 0, 100]));
      await settle();
      expect(c.state.value.phase, ScanPhase.error);
      expect(c.state.value.message,
          'Bilden kunde inte jämföras med biblioteket.');
      expect(camera.calls, contains('stopFrames'));
      expect(saver.calls, isEmpty);
    });

    test('the torch follows the camera; a phone without one says so',
        () async {
      final c = await scanning();
      await c.toggleTorch();
      expect(c.state.value.torchOn, isTrue);
      await c.toggleTorch();
      expect(c.state.value.torchOn, isFalse);
      camera.hasTorch = false;
      await c.toggleTorch();
      expect(c.state.value.torchOn, isFalse);
      expect(c.state.value.coaching, 'Ficklampan gick inte att tända.');
    });

    test('too dark with the torch on: no "Tänd ficklampan"', () async {
      final c = await scanning();
      camera.push(view([0, 0, 0], dark: true));
      await settle();
      expect(c.state.value.coaching, 'För mörkt. Tänd ficklampan.');
      await c.toggleTorch();
      camera.push(view([0, 0, 0], dark: true));
      await settle();
      expect(c.state.value.torchOn, isTrue);
      expect(c.state.value.coaching,
          'För mörkt. Gå närmare eller rikta mot ljuset.');
    });
  });

  group('stop and save', () {
    test('saves the best frames of the found items once, in the background',
        () async {
      final c = await scanning();
      camera.push(view([100, 0, 0])); // A, strong: found
      await settle();
      camera.push(view([40, 60, 40])); // B, some: one frame is not enough
      await settle();
      expect(c.state.value.coverage.where((i) => i.found).map((i) => i.itemName),
          ['Sak A']);

      saver.gate = Completer();
      await c.stop();
      var s = c.state.value;
      // Not blocked by the save.
      expect(s.phase, ScanPhase.stopped);
      expect(s.summary, 'Sparar bilder i Dokument …');
      expect(camera.calls, containsAllInOrder(['stopFrames', 'close']));
      expect(s.coverage,
          const [
            ScanCoverageItem(itemName: 'Sak A', found: true),
            ScanCoverageItem(itemName: 'Sak B', found: false),
            ScanCoverageItem(itemName: 'Sak C', found: false),
          ]);

      expect(saver.calls, hasLength(1));
      final f = saver.calls.single.single;
      expect(f.itemId, 'a');
      expect(f.itemLabel, 'Sak A');
      expect(f.stepIds, ['st.a']);
      expect(f.bytes, [100, 0, 0, 77]);
      expect(f.score, closeTo(1, 1e-9));
      expect(f.capturedAt, at);

      await c.stop(); // a second stop does nothing
      saver.gate!.complete();
      await c.saving;
      await settle();
      expect(saver.calls, hasLength(1));
      s = c.state.value;
      expect(s.summary, '1 bild sparad i Dokument.');
    });

    test('leaving the page mid-scan saves what was found, once', () async {
      final c = await scanning();
      camera.push(view([100, 0, 0]));
      await settle();
      c.dispose();
      await c.saving;
      expect(saver.calls, hasLength(1));
      expect(saver.calls.single.map((f) => f.itemId), ['a']);
      expect(camera.disposed, isTrue);
      c.dispose();
      await c.stop();
      await settle();
      expect(saver.calls, hasLength(1));
    });

    test('leaving after "Stoppa" does not save again', () async {
      final c = await scanning();
      camera.push(view([100, 0, 0]));
      await settle();
      await c.stop();
      await c.saving;
      c.dispose();
      await settle();
      expect(saver.calls, hasLength(1));
    });

    test('the app going to the background ends the scan and saves', () async {
      final c = await scanning();
      camera.push(view([100, 0, 0]));
      await settle();
      c.didChangeAppLifecycleState(AppLifecycleState.paused);
      await settle();
      await c.saving;
      expect(c.state.value.phase, ScanPhase.stopped);
      expect(c.state.value.summary, '1 bild sparad i Dokument.');
      c.didChangeAppLifecycleState(AppLifecycleState.detached);
      c.dispose();
      await settle();
      expect(saver.calls, hasLength(1));
    });

    test('a scan that ends in the error screen saves what was found',
        () async {
      final c = await scanning();
      camera.push(view([100, 0, 0]));
      await settle();
      embedder.failWith = StateError('boom');
      for (final v in [
        [0, 100, 0],
        [0, 0, 100],
        [100, 100, 0],
      ]) {
        camera.push(view(v));
        await settle();
      }
      expect(c.state.value.phase, ScanPhase.error);
      await c.saving;
      expect(saver.calls, hasLength(1));
      expect(saver.calls.single.map((f) => f.itemId), ['a']);
      expect(c.state.value.message,
          'Bilden kunde inte jämföras med biblioteket. '
          '1 bild sparad i Dokument.');
      c.dispose();
      await settle();
      expect(saver.calls, hasLength(1));
    });

    test('a new scan saves its own frames once more', () async {
      final c = await scanning();
      camera.push(view([100, 0, 0]));
      await settle();
      await c.stop();
      await c.saving;
      await c.start();
      expect(c.state.value.phase, ScanPhase.scanning);
      expect(c.state.value.summary, isNull);
      expect(c.state.value.coverage.any((i) => i.found), isFalse);
      camera.push(view([0, 0, 100]));
      await settle();
      await c.stop();
      await c.saving;
      expect(saver.calls, hasLength(2));
      expect(saver.calls.last.map((f) => f.itemId), ['c']);
    });

    test('nothing found: nothing is saved', () async {
      final c = await scanning();
      await c.stop();
      expect(saver.calls, isEmpty);
      expect(c.state.value.summary, 'Inget hittades, så inga bilder sparades.');
    });

    test('a failed save says so', () async {
      final c = await scanning();
      camera.push(view([100, 0, 0]));
      await settle();
      saver.answer = (frames) => const ScanSaveResult(errors: [
            ScanSaveError(itemId: 'a', message: 'x'),
          ]);
      await c.stop();
      await c.saving;
      expect(c.state.value.summary, 'Bilderna kunde inte sparas i Dokument.');
    });

    test('a saver that throws says so too', () async {
      final c = await scanning();
      camera.push(view([100, 0, 0]));
      await settle();
      saver.throwWith = StateError('disk');
      await c.stop();
      await c.saving;
      expect(c.state.value.summary, 'Bilderna kunde inte sparas i Dokument.');
    });

    test('without Dokument the summary says nothing could be saved', () async {
      await figures.prepare();
      final c = make(withSaver: false);
      await c.requestPermission();
      await c.start();
      camera.push(view([100, 0, 0]));
      await settle();
      await c.stop();
      expect(c.state.value.summary,
          'Bilderna kunde inte sparas: Dokument är inte tillgängligt.');
    });

    test('summary texts', () {
      expect(ScanSessionController.saveSummary(const ScanSaveResult(saved: 3)),
          '3 bilder sparade i Dokument.');
      expect(
          ScanSessionController.saveSummary(const ScanSaveResult(
              saved: 2,
              errors: [ScanSaveError(itemId: 'a', message: 'x')])),
          '2 bilder sparade i Dokument. 1 bild kunde inte sparas.');
      expect(
          ScanSessionController.saveSummary(
              const ScanSaveResult(skipped: 2)),
          'Dokument har redan bättre bilder av det som hittades.');
    });
  });

  test('the hint names the missing items in their definite form', () {
    expect(missingItemsHint(equipmentCatalog, {'skyddsdorr'}),
        // A name with "och" in it is shown alone.
        'Visa tätningslisterna och tröskeln');
    expect(missingItemsHint(equipmentCatalog, {'skyddsdorr', 'tatningslister'}),
        'Visa den gastäta dörren och luftslussen');
    final all = {for (final i in equipmentCatalog) i.id};
    expect(
        missingItemsHint(
            equipmentCatalog, all.difference({'filter', 'luftintag'})),
        'Visa filtret och luftintaget');
    expect(missingItemsHint(equipmentCatalog, all), isNull);
  });

  test('no text claims approval or safety', () async {
    final c = await scanning();
    camera.push(view([100, 0, 0]));
    await settle();
    await c.stop();
    await c.saving;
    final s = c.state.value;
    final text = [s.summary, s.coaching, s.message, ...s.coverage.map((i) => i.itemName)]
        .whereType<String>()
        .join(' ')
        .toLowerCase();
    for (final word in ['godkän', 'approved', 'säker', 'safe']) {
      expect(text, isNot(contains(word)));
    }
  });
}

class _BrokenSource implements FigureSource {
  @override
  String get libraryVersion => '1';

  @override
  Future<List<FigureRecord>> figures() async => AxisSource.records;

  @override
  Future<Uint8List> imageBytes(FigureRecord f) async =>
      throw StateError('no asset');
}
