import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Renders screens to PNG files without an emulator.
///
/// `flutter test` normally draws every letter as a box. This loads the real
/// Roboto and Material Icons fonts from the Flutter SDK, so the PNGs show
/// readable Swedish text and icons. Output: `build/screenshots/<name>.png`
///
/// Run: flutter test screenshot_test

final _boundaryKey = GlobalKey();

/// Pixel 6 size: 1080 × 2400 px at 2.625 dpr (411 × 914 logical px).
const phoneSize = Size(1080, 2400);
const phonePixelRatio = 2.625;

Future<void> loadAppFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) {
    throw StateError('FLUTTER_ROOT is not set; run through `flutter test`.');
  }
  final dir = '$root/bin/cache/artifacts/material_fonts';

  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = File('$dir/$f').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  await load('Roboto', [
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf',
    'Roboto-Light.ttf',
  ]);
  await load('MaterialIcons', ['MaterialIcons-Regular.otf']);
}

/// Sets a phone-sized screen and pumps [app] inside a capturable boundary.
Future<void> pumpPhone(WidgetTester tester, Widget app) async {
  tester.view.physicalSize = phoneSize;
  tester.view.devicePixelRatio = phonePixelRatio;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(RepaintBoundary(key: _boundaryKey, child: app));
  await tester.pumpAndSettle();
}

/// Writes the current screen to build/screenshots/[name].png, and, when
/// the app has a dark theme, the same screen in dark mode to
/// build/screenshots/[name]_dark.png.
Future<void> saveScreenshot(WidgetTester tester, String name) async {
  await _capture(tester, name);
  final apps = find.byType(MaterialApp);
  if (apps.evaluate().isEmpty ||
      tester.widget<MaterialApp>(apps.first).darkTheme == null) {
    return;
  }
  tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
  await _settleTheme(tester);
  await _capture(tester, '${name}_dark');
  tester.platformDispatcher.clearPlatformBrightnessTestValue();
  await _settleTheme(tester);
}

/// Lets the theme animation finish. Not pumpAndSettle: some screens show
/// a spinner that never settles.
Future<void> _settleTheme(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _capture(WidgetTester tester, String name) async {
  final boundary =
      _boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: phonePixelRatio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('build/screenshots/$name.png');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(data!.buffer.asUint8List());
  });
}
