import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/guide/step_list.dart';
import 'package:shelter/handover/handover.dart';
import 'package:shelter/storage/storage.dart';
import 'package:sqlite3/sqlite3.dart';

import 'handover_fixtures.dart';

void main() {
  final now = DateTime.utc(2026, 12, 14, 12);
  final t0 = DateTime.utc(2026, 12, 13, 9);
  late StepList steps;
  late String libraryVersion;

  setUpAll(() {
    steps = loadSr15();
    libraryVersion = bundledLibraryVersion();
  });

  HandoverService service(ShelterDatabase db, {String? library}) =>
      HandoverService(
        database: db,
        stepList: steps,
        libraryVersion: library ?? libraryVersion,
        clock: () => now,
      );

  ShelterDatabase openMemory() {
    final db = ShelterDatabase.openInMemory(clock: () => now);
    addTearDown(db.close);
    return db;
  }

  /// Phone A: a profile and the first five steps done, plus junk ids.
  ShelterDatabase phoneA() {
    final db = openMemory();
    db.profile.save(
      const ShelterProfile(
        name: 'Källaren, Storgatan 1',
        places: 60,
        constructionYear: 1995,
        editionId: 'SR15',
        setupCompleted: true,
      ),
    );
    for (var i = 0; i < 5; i++) {
      db.progress.markDone(steps.steps[i].id, at: t0.add(Duration(hours: i)));
    }
    db.progress.markDone('ai.detalj.1', at: t0);
    db.progress.markDone('sr15.not.tips', at: t0);
    return db;
  }

  /// Phone B: another profile and other progress.
  ShelterDatabase phoneB([ShelterDatabase? db]) {
    db ??= openMemory();
    db.profile.save(
      const ShelterProfile(
        name: 'Skyddsrum B',
        places: 30,
        constructionYear: 1993,
        editionId: null,
        setupCompleted: true,
      ),
    );
    db.progress.markDone(steps.steps[0].id, at: t0); // same as A
    db.progress.markDone(steps.steps[1].id, at: t0); // A: t0 + 1 h
    db.progress.markDone(steps.steps[10].id, at: t0); // not done on A
    db.progress.markDone(steps.steps[11].id, at: t0); // not done on A
    return db;
  }

  Map<String, DateTime> libraryProgress(ShelterDatabase db) => {
    for (final MapEntry(:key, :value) in db.progress.asMap().entries)
      if (steps.step(key) != null) key: value,
  };

  test('round trip: phone B shows the same progress as phone A', () {
    final a = phoneA();
    final b = phoneB();

    final code = service(a).buildCode();
    final preview = service(b).preview(code);
    final profile = service(b).apply(preview);

    expect(b.progress.asMap(), libraryProgress(a));
    expect(b.progress.asMap(), hasLength(5));
    expect(profile.constructionYear, 1995);
    expect(profile.editionId, 'SR15');
    expect(profile.name, 'Skyddsrum B');
    expect(profile.places, 30);
    expect(profile.setupCompleted, isTrue);
    expect(b.profile.read(), profile);
  });

  test('preview shows what will happen and writes nothing', () {
    final a = phoneA();
    final b = phoneB();
    final before = b.progress.asMap();

    final preview = service(b).preview(service(a).buildCode());

    expect(preview.libraryVersion, libraryVersion);
    expect(preview.editionId, 'SR15');
    expect(preview.constructionYear, 1995);
    expect(preview.doneCount, 5);
    expect(preview.libraryVersionDiffers, isFalse);
    expect(preview.unknownStepIds, isEmpty);
    expect(preview.addedCount, 3); // steps 2, 3, 4
    expect(preview.changedCount, 1); // step 1
    expect(preview.lostCount, 2); // steps 10, 11
    expect(preview.overwritesProgress, isTrue);
    expect(b.progress.asMap(), before);
  });

  test('a phone with no year or edition keeps the receiver\'s', () {
    final a = openMemory();
    a.progress.markDone(steps.steps[3].id, at: t0);
    final b = phoneB();

    final profile = service(b).apply(service(b).preview(service(a).buildCode()));

    expect(profile.constructionYear, 1993);
    expect(profile.editionId, isNull);
    expect(b.progress.asMap(), {steps.steps[3].id: t0});
  });

  test('an empty handover clears the receiver\'s progress', () {
    final a = openMemory();
    final b = phoneB();
    final preview = service(b).preview(service(a).buildCode());
    expect(preview.doneCount, 0);
    expect(preview.lostCount, 4);
    service(b).apply(preview);
    expect(b.progress.asMap(), isEmpty);
  });

  group('only library steps', () {
    test('junk ids in the sender\'s database are not encoded', () {
      final payload = service(phoneA()).currentPayload();
      expect(payload.steps.map((e) => e.stepId), [
        for (var i = 0; i < 5; i++) steps.steps[i].id,
      ]);
      final decoded = HandoverCodec.decode(
        service(phoneA()).buildCode(),
        now: now,
      );
      expect(
        decoded.steps.map((e) => e.stepId),
        isNot(contains(anyOf('ai.detalj.1', 'sr15.not.tips'))),
      );
    });

    test('unknown ids in a code are dropped and counted', () {
      final code = rawCode({
        'l': libraryVersion,
        't': t0.millisecondsSinceEpoch ~/ 1000,
        's': [
          ['sr15.pelare', 0],
          ['sr99.framtida-steg', 60],
          ['ai.detalj.7', 120],
        ],
      });
      final b = phoneB();
      final preview = service(b).preview(code);
      expect(preview.unknownStepIds, ['sr99.framtida-steg', 'ai.detalj.7']);
      expect(preview.unknownStepCount, 2);
      expect(preview.doneCount, 1);

      service(b).apply(preview);
      expect(b.progress.asMap(), {'sr15.pelare': t0});
    });
  });

  test('a different library version is flagged but can be applied', () {
    final a = phoneA();
    final b = phoneB();
    final code = service(a, library: '2025.6.0').buildCode();

    final preview = service(b).preview(code);
    expect(preview.libraryVersionDiffers, isTrue);
    expect(preview.libraryVersion, '2025.6.0');

    service(b).apply(preview);
    expect(b.progress.asMap(), libraryProgress(a));
  });

  test('a bad code throws a HandoverException and changes nothing', () {
    final b = phoneB();
    final before = b.progress.asMap();
    expect(
      () => service(b).preview('https://example.com'),
      throwsA(isA<HandoverException>()),
    );
    expect(b.progress.asMap(), before);
  });

  test('times on the receiver are whole seconds in UTC', () {
    final a = openMemory();
    final odd = DateTime.utc(2026, 12, 13, 10, 11, 12, 345, 678);
    a.progress.markDone('sr15.elcentral', at: odd);
    final b = openMemory();
    service(b).apply(service(b).preview(service(a).buildCode()));
    final doneAt = b.progress.asMap()['sr15.elcentral']!;
    expect(doneAt, DateTime.utc(2026, 12, 13, 10, 11, 12));
    expect(doneAt.isUtc, isTrue);
  });

  group('apply is all or nothing', () {
    late Directory dir;
    late String path;
    late ShelterDatabase b;
    late Database raw;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('handover_test');
      path = '${dir.path}/${ShelterDatabase.fileName}';
      b = phoneB(ShelterDatabase.openFile(path, clock: () => now));
      // A second connection to the same file, to plant failing triggers.
      raw = sqlite3.open(path);
    });

    tearDown(() {
      raw.close();
      b.close();
      dir.deleteSync(recursive: true);
    });

    test('a failing progress write leaves the old progress and profile', () {
      // Fails on the fourth step A hands over, mid-transaction.
      raw.execute(
        "CREATE TRIGGER fail BEFORE INSERT ON progress "
        "WHEN NEW.step_id = '${steps.steps[3].id}' "
        "BEGIN SELECT RAISE(ABORT, 'test'); END",
      );
      final progress = b.progress.asMap();
      final profile = b.profile.read();
      final preview = service(b).preview(service(phoneA()).buildCode());

      expect(() => service(b).apply(preview), throwsA(isA<SqliteException>()));
      expect(b.progress.asMap(), progress);
      expect(b.profile.read(), profile);
    });

    test('a failing profile write puts the old progress back', () {
      raw.execute(
        "CREATE TRIGGER fail BEFORE UPDATE ON profile "
        "BEGIN SELECT RAISE(ABORT, 'test'); END",
      );
      final progress = b.progress.asMap();
      final profile = b.profile.read();
      final preview = service(b).preview(service(phoneA()).buildCode());

      expect(() => service(b).apply(preview), throwsA(isA<SqliteException>()));
      expect(b.progress.asMap(), progress);
      expect(b.profile.read(), profile);
    });
  });
}
