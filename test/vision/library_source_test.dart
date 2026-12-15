import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/vision/figure_index.dart';

import '../ui/guide/guide_test_app.dart';

void main() {
  test('the real library gives figures with images', () async {
    final guide = loadRealGuide();
    final sw = Stopwatch()..start();
    final figures = await LibraryFigureSource(guide.library).figures();
    // ignore: avoid_print
    print('figures: ${figures.length} in ${sw.elapsedMilliseconds} ms');
    expect(figures, isNotEmpty);
    expect(figures.every((f) => f.assetPath.startsWith('assets/library/')), isTrue);
  });
}
