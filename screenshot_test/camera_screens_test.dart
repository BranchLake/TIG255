import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../test/ui/camera/camera_check_test.dart'
    show cameraApp, realIndex, onePixelPng;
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
}
