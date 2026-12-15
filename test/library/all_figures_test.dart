import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/library/library.dart';

void main() {
  late LibraryRepository repo;
  setUpAll(() => repo = LibraryRepository.openFile('assets/library/library.sqlite'));
  tearDownAll(() => repo.close());

  test('allFigures returns every figure of every source', () {
    final all = repo.allFigures();
    expect(all.map((f) => f.id).toSet().length, all.length);
    // 214 rows: 36 tables, 178 figures, of which 177 have an image.
    expect(all.length, 214);
    final withImage = all
        .where((f) => f.kind == FigureKind.figure && f.assetPath != null);
    expect(withImage.length, 177);
    final sources = withImage.map((f) => f.sourceId).toSet();
    expect(sources, containsAll(['SR15', 'MCF0197', 'OKK', 'MCFU']));
  });

  test('is in document order: sources as in the manifest, then page', () {
    final all = repo.allFigures();
    final order = repo.manifest.sources.map((s) => s.id).toList();
    for (var i = 1; i < all.length; i++) {
      final a = all[i - 1], b = all[i];
      final sa = order.indexOf(a.sourceId), sb = order.indexOf(b.sourceId);
      expect(sa <= sb, isTrue, reason: b.id);
      if (sa == sb) expect(a.page <= b.page, isTrue, reason: b.id);
    }
  });
}
