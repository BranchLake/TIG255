import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/equipment/photo_sanitizer.dart';
import 'package:shelter/ui/camera/camera_check_page.dart';
import 'package:shelter/vision/figure_index.dart';

import '../ui/camera/camera_check_test.dart' show cameraApp, realIndex, onePixelPng;
import 'package:shelter/ui/guide/library_lookup.dart';
import '../ui/guide/guide_test_app.dart';

void main() {
  test('all 177 figures, real assets and real section ids', () async {
    final guide = loadRealGuide();
    final figs = await LibraryFigureSource(guide.library).figures();
    expect(figs.length, 177);
    for (final f in figs) {
      expect(File(f.assetPath).existsSync(), isTrue, reason: f.assetPath);
      expect(guide.library.sectionOrNull(f.sectionId), isNotNull, reason: f.id);
    }
    final prefixes = figs.map((f) => f.id.split(RegExp(r'[:#/_-]')).first).toSet();
    // ignore: avoid_print
    print('id prefixes: $prefixes');
  });

  test('stripPhotoMetadata drops ancillary chunks', () async {
    // Insert a tEXt chunk (fake metadata) after IHDR.
    final b = onePixelPng.toList();
    const marker = 'GPSSECRET';
    final data = [...'Comment'.codeUnits, 0, ...marker.codeUnits];
    final chunk = <int>[0, 0, 0, data.length, ...'tEXt'.codeUnits, ...data, 0, 0, 0, 0];
    b.insertAll(33, chunk);
    final dirty = Uint8List.fromList(b);
    final clean = await stripPhotoMetadata(dirty);
    expect(String.fromCharCodes(clean).contains(marker), isFalse);
    expect(String.fromCharCodes(clean).contains('tEXt'), isFalse);
  });

  testWidgets('360 dp, text scale 1.3: no overflow', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 2400 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('cam2');
    addTearDown(() => dir.deleteSync(recursive: true));
    final guide = loadRealGuide();
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(size: Size(360, 2400), textScaler: TextScaler.linear(1.3)),
      child: cameraApp(library: guide.library, index: realIndex(guide.library, dir), photo: onePixelPng),
    ));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('camera-gallery')));
      for (var i = 0; i < 100; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await tester.pump();
        if (find.textContaining('Liknar ').evaluate().length >= 3) break;
      }
    });
    await tester.pump();
    expect(find.textContaining(RegExp('(Stark|Viss|Svag) likhet')), findsNWidgets(3));
    expect(find.textContaining('%'), findsNothing);
    expect(tester.takeException(), isNull);
    expect(find.text(CameraCheckPage.disclaimer), findsOneWidget);
  });
}
