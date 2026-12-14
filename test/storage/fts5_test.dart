import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

/// Proves the SQLite bundled by `package:sqlite3` has FTS5, which the
/// library keyword search (Issue #5) depends on.
void main() {
  test('bundled SQLite supports FTS5', () {
    // Guard against a silent fallback to the OS SQLite (macOS ships
    // 3.43, Ubuntu 24.04 3.45): package:sqlite3 3.9 bundles 3.54+.
    expect(sqlite3.version.versionNumber, greaterThanOrEqualTo(3050000),
        reason: 'Expected the SQLite bundled by package:sqlite3, '
            'got ${sqlite3.version.libVersion}');

    final db = sqlite3.openInMemory();
    addTearDown(db.close);

    expect(
      db.select("SELECT sqlite_compileoption_used('ENABLE_FTS5') AS on_")
          .first['on_'],
      1,
    );

    db.execute('CREATE VIRTUAL TABLE chunks USING fts5(section_id, body)');
    db.execute('INSERT INTO chunks VALUES (?, ?)', [
      'SR15:7:41',
      'Skyddsrummets ventilationsaggregat ska kunna drivas för hand.',
    ]);
    db.execute('INSERT INTO chunks VALUES (?, ?)', [
      'SR15:6:2',
      'Gastäta dörrar ska stängas och kontrolleras.',
    ]);

    final hits = db.select(
      'SELECT section_id FROM chunks WHERE chunks MATCH ? ORDER BY rank',
      ['ventilationsaggregat'],
    );
    expect(hits.map((r) => r['section_id']), ['SR15:7:41']);

    // Section numbers like "7:41" must be findable (quoted phrase).
    final bySection = db.select(
      'SELECT section_id FROM chunks WHERE chunks MATCH ?',
      ['section_id : "7 41"'],
    );
    expect(bySection.map((r) => r['section_id']), ['SR15:7:41']);
  });
}
