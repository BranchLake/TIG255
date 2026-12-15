import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/storage/storage.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late DateTime now;
  late ShelterDatabase db;

  setUp(() {
    now = DateTime.utc(2026, 3, 1, 12);
    db = ShelterDatabase.openInMemory(clock: () => now);
  });

  tearDown(() => db.close());

  group('schema', () {
    test('new database is at the current schema version', () {
      expect(db.schemaVersionOnDisk, schemaVersion);
    });

    test('file database persists across reopen', () {
      final dir = Directory.systemTemp.createTempSync('shelter_db_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final path = '${dir.path}/${ShelterDatabase.fileName}';

      final first = ShelterDatabase.openFile(path, clock: () => now);
      first.progress.markDone('SR15:1');
      first.profile.save(const ShelterProfile(name: 'Källaren'));
      first.close();

      final second = ShelterDatabase.openFile(path, clock: () => now);
      addTearDown(second.close);
      expect(second.schemaVersionOnDisk, schemaVersion);
      expect(second.progress.isDone('SR15:1'), isTrue);
      expect(second.profile.read().name, 'Källaren');
    });

    test('waits for a lock held by another connection (busy_timeout)', () {
      final dir = Directory.systemTemp.createTempSync('shelter_db_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final path = '${dir.path}/${ShelterDatabase.fileName}';
      final app = ShelterDatabase.openFile(path, clock: () => now);
      addTearDown(app.close);
      final other = sqlite3.open(path);
      addTearDown(other.close);

      other.execute('BEGIN IMMEDIATE');
      final watch = Stopwatch()..start();
      // The lock is never released here, so the write gives up after the
      // timeout instead of failing at once.
      expect(() => app.progress.markDone('x'),
          throwsA(isA<SqliteException>()));
      expect(watch.elapsedMilliseconds, greaterThanOrEqualTo(4500));
      other.execute('ROLLBACK');

      app.progress.markDone('x');
      expect(app.progress.isDone('x'), isTrue);
    });

    test('refuses a database from a newer app version', () {
      final dir = Directory.systemTemp.createTempSync('shelter_db_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final path = '${dir.path}/future.db';
      final raw = sqlite3.open(path)..userVersion = schemaVersion + 1;
      raw.close();

      expect(() => ShelterDatabase.openFile(path), throwsStateError);
    });
  });

  group('profile', () {
    test('is empty before first save', () {
      final p = db.profile.read();
      expect(p, ShelterProfile.empty);
      expect(p.setupCompleted, isFalse);
      expect(p.updatedAt, isNull);
    });

    test('save and read back, with UTC updatedAt', () {
      final saved = db.profile.save(const ShelterProfile(
        name: 'Brf Eken, Storgatan 1',
        places: 120,
        constructionYear: 1962,
        editionId: 'SR15',
        setupCompleted: true,
      ));
      expect(saved.name, 'Brf Eken, Storgatan 1');
      expect(saved.places, 120);
      expect(saved.constructionYear, 1962);
      expect(saved.editionId, 'SR15');
      expect(saved.setupCompleted, isTrue);
      expect(saved.updatedAt, now);
      expect(saved.updatedAt!.isUtc, isTrue);
      expect(db.profile.read(), saved);
    });

    test('update keeps a single row and can clear fields', () {
      db.profile.save(const ShelterProfile(
          name: 'A', places: 40, constructionYear: 1950, editionId: 'SR15'));
      now = now.add(const Duration(minutes: 5));
      final updated = db.profile.save(db.profile.read().copyWith(
          places: null, constructionYear: null, setupCompleted: true));

      expect(updated.name, 'A');
      expect(updated.places, isNull);
      expect(updated.constructionYear, isNull);
      expect(updated.editionId, 'SR15');
      expect(updated.setupCompleted, isTrue);
      expect(updated.updatedAt, now);
    });

    test('places and year are optional', () {
      final saved = db.profile.save(const ShelterProfile(name: 'Storgatan 1'));
      expect(saved.name, 'Storgatan 1');
      expect(saved.places, isNull);
      expect(saved.constructionYear, isNull);
    });

    test('copyWith sets places and leaves other fields', () {
      const p = ShelterProfile(name: 'A', constructionYear: 1970);
      final q = p.copyWith(places: 60);
      expect(q.places, 60);
      expect(q.name, 'A');
      expect(q.constructionYear, 1970);
    });

    test('negative places is rejected by the schema', () {
      expect(() => db.profile.save(const ShelterProfile(places: -1)),
          throwsA(isA<SqliteException>()));
    });
  });

  group('progress', () {
    test('mark done, undone and query', () {
      db.progress.markDone('SR15:7:41');
      expect(db.progress.isDone('SR15:7:41'), isTrue);
      expect(db.progress.all(),
          [ProgressEntry(stepId: 'SR15:7:41', doneAt: now)]);

      db.progress.markUndone('SR15:7:41');
      expect(db.progress.isDone('SR15:7:41'), isFalse);
      expect(db.progress.all(), isEmpty);

      // Unticking something not ticked is a no-op.
      db.progress.markUndone('SR15:7:41');
    });

    test('explicit doneAt is stored as UTC with ms precision', () {
      final local = DateTime(2026, 2, 3, 4, 5, 6, 789);
      db.progress.markDone('s1', at: local);
      final stored = db.progress.asMap()['s1']!;
      expect(stored.isUtc, isTrue);
      expect(stored, local.toUtc());
    });

    test('ticking again overwrites doneAt', () {
      db.progress.markDone('s1');
      now = now.add(const Duration(hours: 1));
      db.progress.markDone('s1');
      expect(db.progress.all().single.doneAt, now);
    });

    test('all() is ordered by doneAt', () {
      db.progress.markDone('b', at: DateTime.utc(2026, 1, 2));
      db.progress.markDone('a', at: DateTime.utc(2026, 1, 3));
      db.progress.markDone('c', at: DateTime.utc(2026, 1, 1));
      expect(db.progress.all().map((e) => e.stepId), ['c', 'b', 'a']);
    });

    test('clear removes everything', () {
      db.progress.markDone('a');
      db.progress.markDone('b');
      db.progress.clear();
      expect(db.progress.all(), isEmpty);
    });

    test('replaceAll replaces existing progress', () {
      db.progress.markDone('old');
      final imported = [
        ProgressEntry(stepId: 'x', doneAt: DateTime.utc(2026, 1, 1)),
        ProgressEntry(stepId: 'y', doneAt: DateTime.utc(2026, 1, 2)),
      ];
      db.progress.replaceAll(imported);
      expect(db.progress.all(), imported);
    });

    test('replaceAll is atomic on bad input', () {
      db.progress.markDone('keep');
      expect(
        () => db.progress.replaceAll([
          ProgressEntry(stepId: 'x', doneAt: now),
          ProgressEntry(stepId: '', doneAt: now),
        ]),
        throwsArgumentError,
      );
      expect(db.progress.all().map((e) => e.stepId), ['keep']);
    });

    test('empty step id is rejected', () {
      expect(() => db.progress.markDone(''), throwsArgumentError);
    });
  });

  group('media', () {
    test('add, list, list by step and delete', () {
      final a = db.media.add(
          filePath: '/data/a.jpg', kind: MediaKind.photo, stepId: 'SR15:1');
      now = now.add(const Duration(seconds: 1));
      final b = db.media.add(
          filePath: '/data/b.mp4', kind: MediaKind.video, label: 'Dörren');

      expect(a.id, isNot(b.id));
      expect(a.createdAt, DateTime.utc(2026, 3, 1, 12));
      expect(db.media.list(), [a, b]);
      expect(db.media.list(stepId: 'SR15:1'), [a]);
      expect(db.media.list(stepId: 'other'), isEmpty);
      expect(db.media.list()[1].kind, MediaKind.video);
      expect(db.media.list()[1].label, 'Dörren');

      expect(db.media.delete(a.id), isTrue);
      expect(db.media.delete(a.id), isFalse);
      expect(db.media.list(), [b]);
    });

    test('listUnassigned returns only media without a step', () {
      final a = db.media.add(
          filePath: '/data/a.jpg', kind: MediaKind.photo, stepId: 'SR15:1');
      now = now.add(const Duration(seconds: 1));
      final b = db.media.add(filePath: '/data/b.jpg', kind: MediaKind.photo);
      now = now.add(const Duration(seconds: 1));
      final c = db.media.add(filePath: '/data/c.mp4', kind: MediaKind.video);

      expect(db.media.listUnassigned(), [b, c]);
      db.media.delete(b.id);
      expect(db.media.listUnassigned(), [c]);
      expect(db.media.list(stepId: 'SR15:1'), [a]);
    });
  });

  group('user documents', () {
    test('add, list and delete', () {
      final d = db.documents.add(filePath: '/data/ritning.pdf', title: 'Ritning');
      expect(db.documents.list(), [d]);
      expect(d.createdAt, now);
      expect(db.documents.delete(d.id), isTrue);
      expect(db.documents.delete(d.id), isFalse);
      expect(db.documents.list(), isEmpty);
    });
  });
}
