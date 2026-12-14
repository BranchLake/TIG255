// Acceptance tests for the storage slice of Issue #1 (tester-owned).
//
// They use the public storage API the way the app will, and open the
// database file with raw `package:sqlite3` where a check needs to look
// underneath the API (row counts, table layout, user_version).
import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/storage/storage.dart';
import 'package:sqlite3/sqlite3.dart';

/// A temp dir with a database path in it, removed after the test.
String _tempDbPath() {
  final dir = Directory.systemTemp.createTempSync('shelter_accept');
  addTearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  return '${dir.path}${Platform.pathSeparator}${ShelterDatabase.fileName}';
}

/// Runs [body] against a raw connection to [path] and closes it.
T _raw<T>(String path, T Function(Database raw) body) {
  final raw = sqlite3.open(path);
  try {
    return body(raw);
  } finally {
    raw.close();
  }
}

void main() {
  late DateTime now;
  late ShelterDatabase db;

  setUp(() {
    now = DateTime.utc(2026, 12, 14, 9, 30);
    db = ShelterDatabase.openInMemory(clock: () => now);
  });

  tearDown(() => db.close());

  // ---------------------------------------------------------------- AC 1
  group('AC1 profile: one shelter per phone', () {
    test('saving twice keeps exactly one row in the file', () {
      final path = _tempDbPath();
      final fileDb = ShelterDatabase.openFile(path, clock: () => now);
      fileDb.profile.save(const ShelterProfile(name: 'Första', places: 10));
      now = now.add(const Duration(minutes: 1));
      fileDb.profile.save(const ShelterProfile(name: 'Andra', places: 20));
      fileDb.close();

      final rows = _raw(path, (r) => r.select('SELECT * FROM profile'));
      expect(rows, hasLength(1));
      expect(rows.single['id'], 1);
      expect(rows.single['name'], 'Andra');
      expect(rows.single['places'], 20);
    });

    test('a second save replaces every field (no merge with old values)', () {
      db.profile.save(const ShelterProfile(
        name: 'Storgatan 1',
        places: 80,
        constructionYear: 1961,
        editionId: 'SR15',
        setupCompleted: true,
      ));
      final second = db.profile.save(const ShelterProfile(name: 'Ny'));
      expect(second.name, 'Ny');
      expect(second.places, isNull);
      expect(second.constructionYear, isNull);
      expect(second.editionId, isNull);
      expect(second.setupCompleted, isFalse);
    });

    test('incoming updatedAt is ignored; the clock decides', () {
      final saved = db.profile.save(ShelterProfile(
        name: 'X',
        updatedAt: DateTime.utc(1999),
      ));
      expect(saved.updatedAt, now);
    });

    test('unicode name (å, ä, ö, emoji, RTL) round-trips exactly', () {
      const name = 'Skyddsrum Åkervägen 3, Älvsjö – Öster 🏠 ملجأ';
      expect(db.profile.save(const ShelterProfile(name: name)).name, name);
      expect(db.profile.read().name, name);
    });

    test('very long name (100 000 chars) round-trips', () {
      final name = 'Ö' * 100000;
      expect(db.profile.save(ShelterProfile(name: name)).name, name);
    });

    test('empty string name is kept as empty, not null', () {
      expect(db.profile.save(const ShelterProfile(name: '')).name, '');
    });

    test('places 0 is allowed, negative places is rejected', () {
      expect(db.profile.save(const ShelterProfile(places: 0)).places, 0);
      expect(() => db.profile.save(const ShelterProfile(places: -5)),
          throwsA(isA<SqliteException>()));
      // The failed save left the earlier row alone.
      expect(db.profile.read().places, 0);
    });

    // Storage does NOT validate the construction year: 0 and negative
    // years are stored as given. Validation is left to the UI.
    test('year 0 and negative years are stored as given (no validation)', () {
      expect(
          db.profile
              .save(const ShelterProfile(constructionYear: 0))
              .constructionYear,
          0);
      expect(
          db.profile
              .save(const ShelterProfile(constructionYear: -1))
              .constructionYear,
          -1);
      expect(
          db.profile
              .save(const ShelterProfile(constructionYear: 99999))
              .constructionYear,
          99999);
    });

    test('setupCompleted round-trips true and back to false', () {
      db.profile.save(const ShelterProfile(setupCompleted: true));
      expect(db.profile.read().setupCompleted, isTrue);
      db.profile.save(db.profile.read().copyWith(setupCompleted: false));
      expect(db.profile.read().setupCompleted, isFalse);
    });

    test('copyWith(name: null) clears the name', () {
      const p = ShelterProfile(name: 'A', places: 3);
      final q = p.copyWith(name: null);
      expect(q.name, isNull);
      expect(q.places, 3);
    });
  });

  // ---------------------------------------------------------------- AC 2
  group('AC2 progress', () {
    test('tick, untick and re-tick', () {
      db.progress.markDone('SR15:7:41');
      db.progress.markUndone('SR15:7:41');
      expect(db.progress.isDone('SR15:7:41'), isFalse);
      now = now.add(const Duration(hours: 2));
      db.progress.markDone('SR15:7:41');
      expect(db.progress.isDone('SR15:7:41'), isTrue);
      expect(db.progress.asMap(), {'SR15:7:41': now});
    });

    test('re-tick with an explicit earlier time overwrites too', () {
      db.progress.markDone('a');
      final earlier = DateTime.utc(2025, 1, 1);
      db.progress.markDone('a', at: earlier);
      expect(db.progress.all().single.doneAt, earlier);
    });

    test('isDone on an unknown id is false', () {
      expect(db.progress.isDone('finns-inte'), isFalse);
    });

    test('empty id is rejected for markDone and replaceAll', () {
      expect(() => db.progress.markDone(''), throwsArgumentError);
      expect(
          () => db.progress
              .replaceAll([ProgressEntry(stepId: '', doneAt: now)]),
          throwsArgumentError);
      expect(db.progress.all(), isEmpty);
    });

    test('replaceAll: bad entry first still leaves old progress', () {
      db.progress.markDone('keep1');
      db.progress.markDone('keep2', at: now.add(const Duration(seconds: 1)));
      final before = db.progress.all();
      expect(
        () => db.progress.replaceAll([
          ProgressEntry(stepId: '', doneAt: now),
          ProgressEntry(stepId: 'x', doneAt: now),
        ]),
        throwsArgumentError,
      );
      expect(db.progress.all(), before);
    });

    test('replaceAll: a throwing iterable rolls back and db stays usable',
        () {
      db.progress.markDone('keep');
      Iterable<ProgressEntry> bad() sync* {
        yield ProgressEntry(stepId: 'x', doneAt: now);
        throw const FormatException('trasig QR');
      }

      expect(() => db.progress.replaceAll(bad()), throwsFormatException);
      expect(db.progress.all().map((e) => e.stepId), ['keep']);
      // No transaction left open: further writes and another replaceAll work.
      db.progress.markDone('after');
      db.progress.replaceAll([ProgressEntry(stepId: 'y', doneAt: now)]);
      expect(db.progress.all().map((e) => e.stepId), ['y']);
    });

    test('replaceAll with duplicate ids keeps one row, the last wins', () {
      db.progress.replaceAll([
        ProgressEntry(stepId: 'dup', doneAt: DateTime.utc(2026, 1, 1)),
        ProgressEntry(stepId: 'other', doneAt: DateTime.utc(2026, 1, 2)),
        ProgressEntry(stepId: 'dup', doneAt: DateTime.utc(2026, 1, 3)),
      ]);
      expect(db.progress.asMap(), {
        'other': DateTime.utc(2026, 1, 2),
        'dup': DateTime.utc(2026, 1, 3),
      });
      expect(db.progress.all(), hasLength(2));
    });

    test('replaceAll with an empty list clears progress', () {
      db.progress.markDone('a');
      db.progress.replaceAll(const []);
      expect(db.progress.all(), isEmpty);
    });

    test('clear on empty progress is a no-op', () {
      db.progress.clear();
      expect(db.progress.all(), isEmpty);
    });

    test('timestamps: UTC, ms precision, pre-1970 and far future', () {
      final cases = {
        'local': DateTime(2026, 6, 30, 23, 59, 59, 999),
        'pre1970': DateTime.utc(1969, 7, 20, 20, 17, 40, 1),
        'future': DateTime.utc(2999, 12, 31, 23, 59, 59, 999),
      };
      cases.forEach((id, t) => db.progress.markDone(id, at: t));
      final map = db.progress.asMap();
      cases.forEach((id, t) {
        expect(map[id]!.isUtc, isTrue, reason: id);
        expect(map[id], t.toUtc(), reason: id);
      });
    });

    test('microseconds are truncated to milliseconds on save', () {
      final t = DateTime.utc(2026, 1, 1, 0, 0, 0, 123, 456);
      db.progress.markDone('us', at: t);
      expect(db.progress.asMap()['us'], DateTime.utc(2026, 1, 1, 0, 0, 0, 123));
    });

    test('ProgressEntry converts a local doneAt to UTC', () {
      final e = ProgressEntry(stepId: 'a', doneAt: DateTime(2026, 1, 1, 12));
      expect(e.doneAt.isUtc, isTrue);
    });

    test('unicode and very long step ids round-trip', () {
      final long = 'SR15:${'x' * 10000}';
      db.progress.markDone('SR15:7:41 – Dörrar');
      db.progress.markDone(long);
      expect(db.progress.isDone('SR15:7:41 – Dörrar'), isTrue);
      expect(db.progress.isDone(long), isTrue);
    });

    test('rapid tick/untick of the same id from concurrent futures ends '
        'in the state of the last call', () async {
      // The API is synchronous, so futures interleave per call, never
      // inside one. 51 calls alternating tick/untick, last one ticks.
      await Future.wait([
        for (var i = 0; i <= 50; i++)
          Future(() => i.isEven
              ? db.progress.markDone('race')
              : db.progress.markUndone('race')),
      ]);
      expect(db.progress.isDone('race'), isTrue);
      expect(db.progress.all(), hasLength(1));
    });

    test('two connections to the same file: tick in one, untick in other',
        () {
      final path = _tempDbPath();
      final a = ShelterDatabase.openFile(path, clock: () => now);
      addTearDown(a.close);
      final b = ShelterDatabase.openFile(path, clock: () => now);
      addTearDown(b.close);

      a.progress.markDone('s');
      expect(b.progress.isDone('s'), isTrue);
      b.progress.markUndone('s');
      expect(a.progress.isDone('s'), isFalse);
      a.progress.markDone('s');
      b.progress.markDone('s', at: DateTime.utc(2020));
      expect(a.progress.asMap(), {'s': DateTime.utc(2020)});
    });

    // The developer's test covers "lock never released -> throws after
    // the timeout". This one covers the useful case: a lock released by
    // another isolate before the timeout runs out -> the write succeeds.
    test('write waits for a lock that another isolate releases in time',
        () async {
      final path = _tempDbPath();
      final app = ShelterDatabase.openFile(path, clock: () => now);
      addTearDown(app.close);

      final locked = ReceivePort();
      final done = ReceivePort();
      await Isolate.spawn(_holdWriteLock, [path, locked.sendPort],
          onExit: done.sendPort);
      await locked.first; // the other isolate now holds the write lock

      final watch = Stopwatch()..start();
      app.progress.markDone('waited');
      watch.stop();
      await done.first;

      expect(app.progress.isDone('waited'), isTrue);
      expect(watch.elapsedMilliseconds, greaterThanOrEqualTo(200),
          reason: 'the write should have waited for the lock');
      expect(watch.elapsedMilliseconds, lessThan(4500),
          reason: 'it should not have run into the 5 s timeout');
    });
  });

  // ---------------------------------------------------------------- AC 3
  group('AC3 media refs', () {
    test('delete of a missing id returns false, also right after an add',
        () {
      final m = db.media.add(filePath: '/a.jpg', kind: MediaKind.photo);
      expect(db.media.delete(m.id + 999), isFalse);
      expect(db.media.delete(-1), isFalse);
      expect(db.media.list(), [m]);
    });

    test('optional step and label are stored as null', () {
      final m = db.media.add(filePath: '/v.mp4', kind: MediaKind.video);
      final read = db.media.list().single;
      expect(read, m);
      expect(read.stepId, isNull);
      expect(read.label, isNull);
      expect(read.kind, MediaKind.video);
      expect(read.createdAt.isUtc, isTrue);
    });

    test('list by step only returns that step, in insert order', () {
      final a1 = db.media.add(
          filePath: '/1.jpg', kind: MediaKind.photo, stepId: 'A');
      db.media.add(filePath: '/2.jpg', kind: MediaKind.photo, stepId: 'B');
      final a2 = db.media.add(
          filePath: '/3.mp4',
          kind: MediaKind.video,
          stepId: 'A',
          label: 'Ventilen, före åtgärd');
      expect(db.media.list(stepId: 'A'), [a1, a2]);
      expect(db.media.list(), hasLength(3));
    });

    test('unicode paths and labels round-trip', () {
      final m = db.media.add(
          filePath: '/data/Bilder/dörr_ö.jpg',
          kind: MediaKind.photo,
          label: 'Gastät dörr – Å/Ä/Ö');
      expect(db.media.list().single, m);
    });

    test('MediaKind.fromDb rejects unknown values', () {
      expect(MediaKind.fromDb('photo'), MediaKind.photo);
      expect(() => MediaKind.fromDb('audio'), throwsFormatException);
    });

    test('schema rejects an unknown kind', () {
      final path = _tempDbPath();
      ShelterDatabase.openFile(path).close();
      _raw(path, (r) {
        expect(
            () => r.execute(
                "INSERT INTO media_refs (file_path, kind, created_at) "
                "VALUES ('/x', 'audio', 0)"),
            throwsA(isA<SqliteException>()));
      });
    });
  });

  // ---------------------------------------------------------------- AC 4
  group('AC4 user documents', () {
    test('documents have their own table and do not mix with media', () {
      final path = _tempDbPath();
      final f = ShelterDatabase.openFile(path, clock: () => now);
      final d = f.documents.add(filePath: '/ritning.pdf', title: 'Ritning');
      f.media.add(filePath: '/bild.jpg', kind: MediaKind.photo);
      expect(f.documents.list(), [d]);
      expect(f.media.list(), hasLength(1));
      f.progress.markDone('a');
      f.progress.clear();
      expect(f.documents.list(), [d]);
      f.close();

      final tables = _raw(
          path,
          (r) => r
              .select("SELECT name FROM sqlite_master WHERE type = 'table' "
                  "ORDER BY name")
              .map((row) => row['name'] as String)
              .toList());
      expect(tables,
          containsAll(['media_refs', 'profile', 'progress', 'user_documents']));
      final docCols = _raw(
          path,
          (r) => r
              .select('PRAGMA table_info(user_documents)')
              .map((row) => row['name'])
              .toList());
      expect(docCols, ['id', 'file_path', 'title', 'created_at']);
      final docs = _raw(path, (r) => r.select('SELECT * FROM user_documents'));
      expect(docs.single['title'], 'Ritning');
    });

    test('add several, delete one, delete missing returns false', () {
      final a = db.documents.add(filePath: '/a.pdf', title: 'Åtgärdslista');
      now = now.add(const Duration(seconds: 1));
      final b = db.documents.add(filePath: '/b.pdf', title: 'Besiktning');
      expect(db.documents.list(), [a, b]);
      expect(db.documents.delete(9999), isFalse);
      expect(db.documents.delete(a.id), isTrue);
      expect(db.documents.list(), [b]);
    });

    test('ids are not reused after delete within a session', () {
      final a = db.documents.add(filePath: '/a.pdf', title: 'A');
      final b = db.documents.add(filePath: '/b.pdf', title: 'B');
      db.documents.delete(a.id);
      final c = db.documents.add(filePath: '/c.pdf', title: 'C');
      expect(c.id, isNot(a.id));
      expect(c.id, greaterThan(b.id));
    });
  });

  // ---------------------------------------------------------------- AC 5
  group('AC5 persistence', () {
    test('all four stores survive close and reopen', () {
      final path = _tempDbPath();
      final first = ShelterDatabase.openFile(path, clock: () => now);
      first.profile.save(const ShelterProfile(
        name: 'Brf Åkern',
        places: 150,
        constructionYear: 1958,
        editionId: 'SR15',
        setupCompleted: true,
      ));
      first.progress.markDone('SR15:6:2',
          at: DateTime.utc(2026, 5, 5, 5, 5, 5, 555));
      final m = first.media.add(
          filePath: '/m.jpg',
          kind: MediaKind.photo,
          stepId: 'SR15:6:2',
          label: 'Före');
      final d = first.documents.add(filePath: '/d.pdf', title: 'Protokoll');
      final profile = first.profile.read();
      first.close();

      final second = ShelterDatabase.openFile(path, clock: () => now);
      addTearDown(second.close);
      expect(second.profile.read(), profile);
      expect(second.progress.asMap(),
          {'SR15:6:2': DateTime.utc(2026, 5, 5, 5, 5, 5, 555)});
      expect(second.media.list(stepId: 'SR15:6:2'), [m]);
      expect(second.documents.list(), [d]);
    });

    test('newer user_version: open throws, file is untouched and unlocked',
        () {
      final path = _tempDbPath();
      final app = ShelterDatabase.openFile(path, clock: () => now);
      app.profile.save(const ShelterProfile(name: 'Behåll mig'));
      app.progress.markDone('keep');
      app.close();
      _raw(path, (r) => r.userVersion = schemaVersion + 1);
      final bytesBefore = File(path).readAsBytesSync();

      expect(() => ShelterDatabase.openFile(path), throwsStateError);

      expect(File(path).readAsBytesSync(), bytesBefore,
          reason: 'the refused open must not write to the file');
      _raw(path, (r) {
        expect(r.userVersion, schemaVersion + 1);
        expect(r.select('PRAGMA integrity_check').single.values.single, 'ok');
        expect(r.select('SELECT name FROM profile').single['name'],
            'Behåll mig');
        expect(r.select('SELECT step_id FROM progress').single['step_id'],
            'keep');
        // Not locked: another connection can still write.
        r.execute('INSERT INTO progress VALUES (?, ?)', ['w', 0]);
      });
    });

    test('a failed v0 -> v1 migration rolls back and leaves user_version 0',
        () {
      final path = _tempDbPath();
      // A conflicting table makes CREATE TABLE profile fail mid-migration.
      _raw(path, (r) => r.execute('CREATE TABLE profile (x TEXT)'));
      expect(() => ShelterDatabase.openFile(path),
          throwsA(isA<SqliteException>()));
      _raw(path, (r) {
        expect(r.userVersion, 0);
        final tables = r
            .select("SELECT name FROM sqlite_master WHERE type = 'table'")
            .map((row) => row['name'])
            .toList();
        expect(tables, ['profile']);
      });
    });

    test('a file that is not a database throws instead of being overwritten',
        () {
      final path = _tempDbPath();
      File(path).writeAsStringSync('inte en databas ' * 100);
      expect(() => ShelterDatabase.openFile(path),
          throwsA(isA<SqliteException>()));
      expect(File(path).readAsStringSync(), 'inte en databas ' * 100);
    });

    test('in-memory databases are independent of each other', () {
      final other = ShelterDatabase.openInMemory();
      addTearDown(other.close);
      db.progress.markDone('only-here');
      expect(other.progress.isDone('only-here'), isFalse);
    });
  });

  // ---------------------------------------------------------------- AC 6
  group('AC6 FTS5 (bundled SQLite)', () {
    late Database fts;

    setUp(() {
      fts = sqlite3.openInMemory();
      fts.execute('CREATE VIRTUAL TABLE chunks USING fts5(section_id, body)');
      fts.execute('INSERT INTO chunks VALUES (?, ?)', [
        'SR15:7:41',
        'Enligt 7:41 ska ventilationsaggregatet kunna drivas för hand.',
      ]);
      fts.execute('INSERT INTO chunks VALUES (?, ?)', [
        'SR15:6:2',
        'Gastäta dörrar ska stängas. Se även 41 och 7 i bilagan.',
      ]);
    });

    tearDown(() => fts.close());

    List<Object?> match(String q) => fts
        .select('SELECT section_id FROM chunks WHERE chunks MATCH ? '
            'ORDER BY rank', [q])
        .map((r) => r['section_id'])
        .toList();

    test('the bundled SQLite (not the system one) is loaded', () {
      // macOS ships 3.43.x and Ubuntu 24.04 ships 3.45.x.
      expect(sqlite3.version.versionNumber, greaterThanOrEqualTo(3050000),
          reason: sqlite3.version.libVersion);
      expect(
          fts.select("SELECT sqlite_compileoption_used('ENABLE_FTS5') AS f")
              .single['f'],
          1);
    });

    test('raw `7:41` typed by a user is an FTS5 syntax error', () {
      // FTS5 reads `7:41` as "column 7, term 41".
      expect(() => match('7:41'), throwsA(isA<SqliteException>()));
      expect(() => match('SR15:7:41'), throwsA(isA<SqliteException>()));
    });

    test('quoted "7:41" is a phrase and finds the section in id and body',
        () {
      expect(match('"7:41"'), ['SR15:7:41']);
      // ...and it is a phrase, so "41 och 7" elsewhere does not match.
      expect(match('"7:41"'), isNot(contains('SR15:6:2')));
    });

    test('quoting with embedded double quotes escaped stays safe', () {
      // User input `7:41 "dörr` quoted by doubling inner quotes.
      String quote(String s) => '"${s.replaceAll('"', '""')}"';
      expect(() => match(quote('7:41 "dörr')), returnsNormally);
    });

    test('unicode61 folds å/ä/ö by default (dorrar finds dörrar)', () {
      // Matters for Issue #5: "får" and "far" collide unless the table
      // is created with remove_diacritics 0.
      expect(match('dorrar'), ['SR15:6:2']);
      expect(match('dörrar'), ['SR15:6:2']);
      expect(match('GASTÄTA'), ['SR15:6:2']);
    });

    test('prefix search works', () {
      expect(match('ventilation*'), ['SR15:7:41']);
    });
  });

  // ---------------------------------------------------------------- AC 7
  group('AC7 injection into widget tests', () {
    testWidgets('a checkbox ticks and unticks a step in an in-memory db',
        (tester) async {
      final mem = ShelterDatabase.openInMemory(
          clock: () => DateTime.utc(2026, 12, 14, 10));
      addTearDown(mem.close);

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: _StepTile(database: mem, stepId: 'SR15:7:41')),
      ));

      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      expect(mem.progress.isDone('SR15:7:41'), isTrue);
      expect(mem.progress.asMap()['SR15:7:41'],
          DateTime.utc(2026, 12, 14, 10));
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);

      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      expect(mem.progress.isDone('SR15:7:41'), isFalse);
    });
  });

  // ---------------------------------------------------------------- AC 9
  group('AC9 no UI in the storage layer', () {
    test('lib/storage imports no Flutter UI library', () {
      final files = Directory('lib/storage')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));
      expect(files, isNotEmpty);
      for (final f in files) {
        final src = f.readAsStringSync();
        expect(src, isNot(contains("package:flutter/")), reason: f.path);
        expect(src, isNot(contains('package:material_ui/')), reason: f.path);
      }
    });
  });
}

/// Isolate entry point: takes the write lock on args[0], tells args[1],
/// holds it for 500 ms, then releases it.
void _holdWriteLock(List<Object> args) {
  final raw = sqlite3.open(args[0] as String);
  raw.execute('BEGIN IMMEDIATE');
  raw.execute('INSERT INTO progress VALUES (?, ?)', ['other', 0]);
  (args[1] as SendPort).send(true);
  sleep(const Duration(milliseconds: 500));
  raw.execute('COMMIT');
  raw.close();
}

class _StepTile extends StatefulWidget {
  const _StepTile({required this.database, required this.stepId});

  final ShelterDatabase database;
  final String stepId;

  @override
  State<_StepTile> createState() => _StepTileState();
}

class _StepTileState extends State<_StepTile> {
  @override
  Widget build(BuildContext context) {
    final done = widget.database.progress.isDone(widget.stepId);
    return CheckboxListTile(
      title: const Text('Kontrollera ventilationen'),
      value: done,
      onChanged: (v) => setState(() => v == true
          ? widget.database.progress.markDone(widget.stepId)
          : widget.database.progress.markUndone(widget.stepId)),
    );
  }
}
