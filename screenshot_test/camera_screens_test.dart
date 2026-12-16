import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ui/theme.dart';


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
import '../test/ui/fake_model_installer.dart';
import '../test/vision/own_photo_index_test.dart' show FakeOwnSource;
import '../test/vision/vision_fakes.dart';
import '../test/ui/camera/camera_check_test.dart'
    show cameraApp, realIndex, onePixelPng, FakePickers;
import '../test/ui/guide/guide_test_app.dart';
import 'screenshot_helper.dart';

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
            debugShowCheckedModeBanner: false,
            theme: buildShelterTheme(),
            darkTheme: buildShelterDarkTheme(),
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
}
