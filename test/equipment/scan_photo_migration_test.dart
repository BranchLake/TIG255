import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/storage/schema.dart' as schema;
import 'package:shelter/storage/storage.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('a v2 database migrates to v3 and keeps its photos untagged', () {
    final dir = Directory.systemTemp.createTempSync('scan_migration');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/${ShelterDatabase.fileName}';

    final raw = sqlite3.open(path);
    schema.migrations[0](raw);
    schema.migrations[1](raw);
    raw.userVersion = 2;
    raw.execute(
      'INSERT INTO media_refs (file_path, kind, step_id, label, created_at) '
      "VALUES ('/eq/1-0.png', 'photo', 'SR15:7:41', 'Dörren', 1000), "
      "('/eq/2-1.mp4', 'video', NULL, NULL, 2000)",
    );
    raw.close();

    final db = ShelterDatabase.openFile(path);
    addTearDown(db.close);
    expect(schema.schemaVersion, 3);
    expect(db.schemaVersionOnDisk, 3);

    final rows = db.media.list();
    expect(rows, hasLength(2));
    expect(rows.first.filePath, '/eq/1-0.png');
    expect(rows.first.stepId, 'SR15:7:41');
    expect(rows.first.label, 'Dörren');
    expect(rows.first.kind, MediaKind.photo);
    expect(rows.every((r) => r.source == null && !r.isScanPhoto), isTrue);

    final scan = db.media.add(
        filePath: '/eq/scan.x.1.3-2.png',
        kind: MediaKind.photo,
        source: MediaRef.scanSource);
    expect(scan.isScanPhoto, isTrue);
    expect(db.media.list().last, scan);
  });
}
