import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/guide/edition_rule.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('every year maps deterministically', () {
    final now = DateTime.now().year;
    for (var y = 1938; y <= now; y++) {
      final a = EditionRule.forYear(y)!;
      final b = EditionRule.forYear(y)!;
      expect(a.ruleSetId, b.ruleSetId);
      expect(a.ambiguous, b.ambiguous);
      expect(a.guideEditionId, b.guideEditionId);
      expect(a.sourceSectionId, 'SK16:1');
      expect(a.guideEditionId, y >= 1992 ? 'SR15' : isNull);
    }
  });

  test('out of range gives no match', () {
    expect(EditionRule.forYear(1937), isNull);
    expect(EditionRule.forYear(DateTime.now().year + 1), isNull);
  });

  test('boundary years are ambiguous with the other candidate', () {
    const expected = {
      1940: ('S3', 'A6'),
      1945: ('S7', 'S3'),
      1950: ('Askr', 'S7'),
      1961: ('Nskr', 'Askr'),
      1974: ('TB74', 'Nskr'),
      1978: ('TB78', 'TB74'),
      1992: ('SR', 'TB78'),
    };
    final now = DateTime.now().year;
    for (var y = 1938; y <= now; y++) {
      final m = EditionRule.forYear(y)!;
      final e = expected[y];
      expect(m.ambiguous, e != null, reason: '$y');
      if (e != null) {
        expect(m.ruleSetId, e.$1);
        expect(m.otherCandidate!.id, e.$2);
      } else {
        expect(m.otherCandidate, isNull);
      }
    }
  });

  test('sample years and types', () {
    expect(EditionRule.forYear(1939)!.ruleSetId, 'A6');
    expect(EditionRule.forYear(1970)!.shelterType, 2);
    expect(EditionRule.forYear(1985)!.ruleSetName, 'TB 78');
    expect(EditionRule.forYear(2000)!.shelterType, 3);
  });

  test('table matches the SK16:1 text', () {
    final db = sqlite3.open('assets/library/library.sqlite',
        mode: OpenMode.readOnly);
    addTearDown(db.close);
    final text = db
        .select('SELECT text FROM sections WHERE id = ?', ['SK16:1'])
        .first['text'] as String;
    for (final r in EditionRule.table) {
      final to = r.to == null ? '' : '${r.to}';
      expect(text, contains('${r.id} ${r.from}-$to'), reason: r.id);
    }
  });
}
