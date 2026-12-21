import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';


import 'package:shelter/ui/camera/camera_check_page.dart';
import 'package:shelter/ui/camera/camera_scope.dart';
import 'package:shelter/ui/state/app_scope.dart';
import 'package:shelter/ui/state/guide_controller.dart';
import 'package:shelter/ui/state/model_status.dart';
import 'package:shelter/ui/state/profile_controller.dart';
import 'package:shelter/vision/figure_index.dart';
import 'package:shelter/vision/own_photo_index.dart';
import '../test/ui/camera/camera_assess_test.dart'
    show RecordingAnalyzer, PngEmbedder;
import '../test/ui/ask/ask_test_support.dart' show photoCheckAnswer;
import '../test/ui/fake_model_installer.dart';
import '../test/vision/own_photo_index_test.dart' show FakeOwnSource;
import '../test/vision/vision_fakes.dart';
import '../test/ui/camera/camera_check_test.dart'
    show cameraApp, realIndex, onePixelPng, FakePickers;
import '../test/ui/guide/guide_test_app.dart';
import 'screenshot_helper.dart';

/// 20 figures, so the progress can stop at 45 %.
class _TwentyFigures extends FakeSource {
  @override
  Future<List<FigureRecord>> figures() async => [
        for (var i = 0; i < 20; i++)
          FigureRecord(
              id: 'F$i', label: 'Figur $i', sectionId: 'S', assetPath: 'x'),
      ];

  @override
  Future<Uint8List> imageBytes(FigureRecord f) async => Uint8List(1);
}

/// Embeds [stopAfter] images, then waits for ever.
class _StoppingEmbedder extends FakeEmbedder {
  _StoppingEmbedder(this.stopAfter);
  final int stopAfter;

  @override
  Future<List<double>> embedImage(Uint8List b) async {
    if (imageCalls >= stopAfter) await Completer<void>().future;
    return super.embedImage(b);
  }
}

/// 2.3 Kamerakoll (Issue #9).
void main() {
  setUpAll(loadAppFonts);

  testWidgets('2.3 Kamerakoll med träffar', (tester) async {
    final dir = Directory.systemTemp.createTempSync('camshot');
    addTearDown(() => dir.deleteSync(recursive: true));
    final guide = loadRealGuide();
    await pumpPhone(
        tester,
        cameraApp(
            library: guide.library,
            index: realIndex(guide.library, dir),
            photo: onePixelPng));
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('camera-gallery')));
      for (var i = 0; i < 100; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await tester.pump();
        if (find.textContaining('Liknar').evaluate().isNotEmpty) break;
      }
    });
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '2_3_kamerakoll_traffar');
  });

  testWidgets('2.3 Kamerakoll förbereder bibliotekets bilder',
      (tester) async {
    final dir = Directory.systemTemp.createTempSync('camshot3');
    addTearDown(() => dir.deleteSync(recursive: true));
    await pumpPhone(
        tester,
        cameraApp(
            library: null,
            index: FigureIndex(
                source: _TwentyFigures(),
                embedder: _StoppingEmbedder(9),
                cacheFile: File('${dir.path}/v.json'))));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
    expect(find.text('Förbereder bibliotekets bilder … 45 %'), findsOneWidget);
    await saveScreenshot(tester, '2_3_kamerakoll_forbereder');
  });

  testWidgets('2.3 Kamerakoll stöds inte', (tester) async {
    await pumpPhone(tester, cameraApp(library: null, index: null));
    await saveScreenshot(tester, '2_3_kamerakoll_stods_inte');
  });

  testWidgets('2.3 Kamerakoll med egna bilder och AI-bedömning',
      (tester) async {
    final dir = Directory.systemTemp.createTempSync('camshot2');
    addTearDown(() => dir.deleteSync(recursive: true));
    final db = openGuideDatabase();
    final guide = GuideController(db.progress, content: loadRealGuide());
    final embedder = PngEmbedder();
    await pumpPhone(
        tester,
        AppScope(
          profile: ProfileController(db),
          model: ModelStatusController(FakeModelInstaller()),
          guide: guide,
          libraryVersion: '1',
          analyzer: RecordingAnalyzer(),
          child: MaterialApp(
            home: CameraScope(
              index: FigureIndex(
                  source: FakeSource(),
                  embedder: embedder,
                  cacheFile: File('${dir.path}/f.json')),
              ownPhotos: OwnPhotoIndex(
                  source: FakeOwnSource(),
                  embedder: embedder,
                  cacheFile: File('${dir.path}/o.json')),
              pickers: FakePickers(onePixelPng),
              child: CameraCheckPage(stepId: guide.content!.steps.steps.first.id),
            ),
          ),
        ));
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('camera-gallery')));
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('camera-assess')), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const ValueKey('camera-assess')));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '2_3_kamerakoll_egna_bilder_bedomning');
  });

  testWidgets('2.3 Kamerakoll, bedömning punkt för punkt', (tester) async {
    final dir = Directory.systemTemp.createTempSync('camshot4');
    addTearDown(() => dir.deleteSync(recursive: true));
    final db = openGuideDatabase();
    final guide = GuideController(db.progress, content: loadRealGuide());
    final embedder = PngEmbedder();
    await pumpPhone(
        tester,
        AppScope(
          profile: ProfileController(db),
          model: ModelStatusController(FakeModelInstaller(installed: true))
            ..refresh(),
          guide: guide,
          libraryVersion: '1',
          analyzer: RecordingAnalyzer(answer: photoCheckAnswer()),
          child: MaterialApp(
            home: CameraScope(
              index: FigureIndex(
                  source: FakeSource(),
                  embedder: embedder,
                  cacheFile: File('${dir.path}/f.json')),
              ownPhotos: OwnPhotoIndex(
                  source: FakeOwnSource(),
                  embedder: embedder,
                  cacheFile: File('${dir.path}/o.json')),
              pickers: FakePickers(onePixelPng),
              child: CameraCheckPage(stepId: guide.content!.steps.steps.first.id),
            ),
          ),
        ));
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('camera-gallery')));
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('camera-assess')), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const ValueKey('camera-assess')));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('photo-checks')), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '2_3_kamerakoll_bedomning_punkter');
  });
}
