import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/ui/documents/pdf_pager.dart';

void main() {
  test('pageAtFraction covers first, last, one page and out of range', () {
    expect(pageAtFraction(0, 180), 1);
    expect(pageAtFraction(1, 180), 180);
    expect(pageAtFraction(-1, 180), 1);
    expect(pageAtFraction(2, 180), 180);
    expect(pageAtFraction(0.5, 1), 1);
    expect(pageAtFraction(1, 2), 2);
    for (var n = 1; n <= 50; n++) {
      for (var p = 1; p <= n; p++) {
        expect(pageAtFraction(pageProgress(p, n), n), p, reason: '$p of $n');
      }
    }
  });

  test('FakePdfPager ignores nothing it should not: progress bounds', () {
    final p = FakePdfPager(page: 1, pageCount: 1);
    expect(p.progress, 0);
    p.pageCount = 10;
    p.jumpToPage(10);
    expect(p.progress, 1);
  });
}
