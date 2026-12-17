// The background catch-up at start (ShelterApp._prepareFigures): with the
// image model installed, figures without vectors are embedded at once.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/main.dart';
import 'package:shelter/vision/figure_index.dart';

import '../../vision/vision_fakes.dart';
import '../fake_model_installer.dart';
import '../guide/guide_test_app.dart';
import '../test_app.dart';

/// [HashEmbedder] that counts its image calls.
class _CountingEmbedder extends HashEmbedder {
  _CountingEmbedder({super.available});

  @override
  Future<List<double>> embedImage(Uint8List b) {
    imageCalls++;
    return super.embedImage(b);
  }
}

void main() {
  late Directory dir;
  late File cache;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('prepare_startup');
    cache = File('${dir.path}/figure_vectors.json');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  /// Starts the app, and waits until [done] or 4 s have passed.
  Future<void> start(WidgetTester tester, _CountingEmbedder e,
      {bool Function()? done}) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(ShelterApp(
        database: openTestDatabase(profile: completedProfile),
        installer: FakeModelInstaller(),
        guide: loadRealGuide(),
        figureCacheFile: cache,
        figureEmbedder: () => e,
      ));
      // Let the background build (real asset and file I/O) finish.
      for (var k = 0; k < 200 && !(done?.call() ?? false); k++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump();
      }
    });
    await tester.pump();
  }

  int cachedCount() =>
      ((jsonDecode(cache.readAsStringSync()) as Map)['vectors'] as Map)
          .length;

  testWidgets('model installed, figures not prepared: startup prepares them '
      'in the background', (tester) async {
    final total = (await tester.runAsync(
        () => LibraryFigureSource(loadRealGuide().library).figures()))!
        .length;
    final e = _CountingEmbedder();
    await start(tester, e,
        done: () => cache.existsSync() && cachedCount() == total);
    expect(e.imageCalls, total);
    expect(cachedCount(), total);
  });

  testWidgets('already prepared: startup embeds nothing', (tester) async {
    final guide = loadRealGuide();
    await tester.runAsync(() => FigureIndex(
          source: LibraryFigureSource(guide.library),
          embedder: _CountingEmbedder(),
          cacheFile: cache,
        ).prepare());
    final e = _CountingEmbedder();
    await start(tester, e, done: () => e.imageCalls > 0);
    expect(e.imageCalls, 0);
  });

  testWidgets('model not installed: startup embeds nothing', (tester) async {
    final e = _CountingEmbedder(available: false);
    await start(tester, e, done: () => e.imageCalls > 0);
    expect(e.imageCalls, 0);
    expect(cache.existsSync(), isFalse);
  });
}
