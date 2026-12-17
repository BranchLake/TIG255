import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/language.dart';
import 'package:shelter/vision/figure_index.dart';

import '../test/ui/camera/camera_check_test.dart' show cameraApp;
import '../test/vision/vision_fakes.dart';
import 'screenshot_helper.dart';

class _NoLanguageStore implements LanguageStore {
  @override
  Future<String?> read() async => null;

  @override
  Future<void> write(String language) async {}
}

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

class _StoppingEmbedder extends FakeEmbedder {
  _StoppingEmbedder(this.stopAfter);
  final int stopAfter;

  @override
  Future<List<double>> embedImage(Uint8List b) async {
    if (imageCalls >= stopAfter) await Completer<void>().future;
    return super.embedImage(b);
  }
}

/// Kamerakoll's preparing and failed states in English (Mer → Språk).
void main() {
  setUpAll(loadAppFonts);
  setUp(() {
    LanguageSettings.instance = LanguageSettings(store: _NoLanguageStore())
      ..language.value = AppLanguage.en;
  });
  tearDown(() => LanguageSettings.instance = LanguageSettings());

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
  }

  testWidgets('2.3 Kamerakoll preparing, English', (tester) async {
    final dir = Directory.systemTemp.createTempSync('camshot_en');
    addTearDown(() => dir.deleteSync(recursive: true));
    await pumpPhone(
        tester,
        cameraApp(
            library: null,
            index: FigureIndex(
                source: _TwentyFigures(),
                embedder: _StoppingEmbedder(9),
                cacheFile: File('${dir.path}/v.json'))));
    await settle(tester);
    expect(find.text('Preparing the library pictures … 45 %'), findsOneWidget);
    await saveScreenshot(tester, '2_3_kamerakoll_forbereder_english');
  });

  testWidgets('2.3 Kamerakoll prepare failed, English', (tester) async {
    final dir = Directory.systemTemp.createTempSync('camshot_en2');
    addTearDown(() => dir.deleteSync(recursive: true));
    await pumpPhone(
        tester,
        cameraApp(
            library: null,
            index: FigureIndex(
                source: _TwentyFigures(),
                embedder: FailingEmbedder(failAt: 5),
                cacheFile: File('${dir.path}/v.json'))));
    await settle(tester);
    expect(find.text('The library pictures could not be prepared. Try again.'),
        findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    await saveScreenshot(tester, '2_3_kamerakoll_forbereder_misslyckades_english');
  });
}
