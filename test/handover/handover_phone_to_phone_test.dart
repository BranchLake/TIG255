// Tester: Issue #11 acceptance criteria 1-4 and 6-9, phone A to phone B.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/guide/step_list.dart';
import 'package:shelter/handover/handover.dart';
import 'package:shelter/storage/storage.dart';
import 'package:sqlite3/sqlite3.dart';

import 'handover_fixtures.dart';

void main() {
  final now = DateTime.utc(2026, 12, 15, 12);
  late StepList list;
  late String lib;

  setUpAll(() {
    list = loadSr15();
    lib = bundledLibraryVersion();
  });

  ShelterDatabase mem() {
    final db = ShelterDatabase.openInMemory(clock: () => now);
    addTearDown(db.close);
    return db;
  }

  HandoverService svc(ShelterDatabase db, {String? library, DateTime? clock}) =>
      HandoverService(
        database: db,
        stepList: list,
        libraryVersion: library ?? lib,
        clock: () => clock ?? now,
      );

  Map<String, Object?> rawJson(String code) =>
      jsonDecode(
            utf8.decode(
              zlib.decode(
                base64Url.decode(base64Url.normalize(code.substring(7))),
              ),
            ),
          )
          as Map<String, Object?>;

  int sec(DateTime t) => t.millisecondsSinceEpoch ~/ 1000;

  test('done-when: 200 random phone pairs end with equal progress', () {
    final r = Random(11);
    for (var trial = 0; trial < 200; trial++) {
      final a = mem(), b = mem();
      if (r.nextBool()) {
        a.profile.save(
          const ShelterProfile(constructionYear: 1996, editionId: 'SR15'),
        );
      }
      b.profile.save(
        const ShelterProfile(name: 'B', places: 20, constructionYear: 2001),
      );
      for (final db in [a, b]) {
        for (final s in list.steps) {
          if (r.nextBool()) {
            db.progress.markDone(
              s.id,
              at: now.subtract(
                Duration(
                  seconds: r.nextInt(200 * 86400),
                  milliseconds: r.nextInt(1000),
                ),
              ),
            );
          }
        }
        db.progress.markDone('ai.detalj.${r.nextInt(9)}', at: now);
        db.progress.markDone(list.notes.first.id, at: now);
      }
      final aMap = a.progress.asMap(), bMap = b.progress.asMap();
      final bAll = b.progress.all(), bProfile = b.profile.read();

      final code = svc(a).buildCode();
      final json = rawJson(code);
      // Criterion 1: only library step ids, only the documented keys.
      expect(json.keys.toSet().difference({'l', 'e', 'y', 't', 's'}), isEmpty);
      for (final e in json['s'] as List) {
        expect(list.step((e as List).first as String), isNotNull);
      }

      final preview = svc(b).preview(code);
      // Criterion 4: preview writes nothing, and its counts are right.
      expect(b.progress.all(), bAll);
      expect(b.profile.read(), bProfile);
      var added = 0, changed = 0, lost = 0;
      for (final s in list.steps) {
        final x = aMap[s.id], y = bMap[s.id];
        if (x != null && y == null) added++;
        if (x != null && y != null && sec(x) != sec(y)) changed++;
        if (x == null && y != null) lost++;
      }
      expect(
        [preview.addedCount, preview.changedCount, preview.lostCount],
        [added, changed, lost],
      );
      expect(preview.unknownStepIds, isEmpty);

      final profile = svc(b).apply(preview);
      // Criterion 2: same done set and doneAt (to the second, UTC).
      for (final s in list.steps) {
        final x = aMap[s.id], y = b.progress.asMap()[s.id];
        expect(y == null, x == null, reason: s.id);
        if (x != null) {
          expect(y!.isUtc, isTrue);
          expect(sec(y), sec(x));
        }
      }
      expect(profile.name, 'B');
      expect(profile.places, 20);
      expect(
        profile.constructionYear,
        a.profile.read().constructionYear ?? 2001,
      );
    }
  });

  test(
    'a different library version warns but imports; unknown ids counted',
    () {
      final a = mem()..progress.markDone(list.steps[2].id, at: now);
      final b = mem();
      final code = rawCode({
        'l': '2099.1.0',
        't': sec(now),
        's': [
          [list.steps[2].id, 0],
          ['sr16.nytt-steg', 5],
          ['ai.detalj.1', 6],
        ],
      });
      final p = svc(b).preview(code);
      expect(p.libraryVersionDiffers, isTrue);
      expect(p.unknownStepCount, 2);
      svc(b).apply(p);
      expect(b.progress.asMap().keys, [list.steps[2].id]);
      expect(svc(a).preview(svc(a).buildCode()).libraryVersionDiffers, isFalse);
    },
  );

  test('sub-second differences do not count as changed; one second does', () {
    final a = mem(), b = mem();
    final t = DateTime.utc(2026, 12, 14, 10, 0, 0, 100);
    a.progress.markDone(list.steps[0].id, at: t);
    b.progress.markDone(
      list.steps[0].id,
      at: t.add(const Duration(milliseconds: 800)),
    );
    a.progress.markDone(list.steps[1].id, at: t);
    b.progress.markDone(
      list.steps[1].id,
      at: t.add(const Duration(seconds: 1)),
    );
    final p = svc(b).preview(svc(a).buildCode());
    expect([p.addedCount, p.changedCount, p.lostCount], [0, 1, 0]);
    expect(p.overwritesProgress, isTrue);
  });

  group('deterministic encoding (criterion 8)', () {
    test('same state gives the same code, whatever the insert order', () {
      final a = mem(), c = mem();
      final times = {
        for (var i = 0; i < list.steps.length; i += 2)
          list.steps[i].id: now.subtract(
            Duration(hours: i, milliseconds: i * 7),
          ),
      };
      for (final e in times.entries) {
        a.progress.markDone(e.key, at: e.value);
      }
      for (final e in times.entries.toList().reversed) {
        c.progress.markDone(e.key, at: e.value);
      }
      for (final db in [a, c]) {
        db.profile.save(
          const ShelterProfile(constructionYear: 1999, editionId: 'SR15'),
        );
      }
      expect(svc(a).buildCode(), svc(a).buildCode());
      expect(svc(c).buildCode(), svc(a).buildCode());
      // After a handover B hands over exactly what it got.
      final b = mem();
      svc(b).apply(svc(b).preview(svc(a).buildCode()));
      expect(svc(b).buildCode(), svc(a).buildCode());
    });
  });

  group('edge cases (criterion 9)', () {
    test('nothing done', () {
      final code = svc(mem()).buildCode();
      expect(rawJson(code)['s'], isEmpty);
      expect(rawJson(code)['t'], 0);
      expect(svc(mem()).preview(code).doneCount, 0);
    });

    test('year without edition, and edition without year', () {
      final b =
          mem()
            ..profile.save(
              const ShelterProfile(constructionYear: 1993, editionId: 'SR15'),
            );
      final a1 =
          mem()..profile.save(const ShelterProfile(constructionYear: 2005));
      var p = svc(b).apply(svc(b).preview(svc(a1).buildCode()));
      expect([p.constructionYear, p.editionId], [2005, 'SR15']);
      final a2 = mem()..profile.save(const ShelterProfile(editionId: 'SR15'));
      b.profile.save(const ShelterProfile(constructionYear: 1993));
      p = svc(b).apply(svc(b).preview(svc(a2).buildCode()));
      expect([p.constructionYear, p.editionId], [1993, 'SR15']);
    });

    test(
      'doneAt exactly at receiver now + 1 day passes; one second more fails',
      () {
        final edge = now.add(const Duration(days: 1));
        String one(DateTime t) => rawCode({
          'l': lib,
          't': sec(t),
          's': [
            [list.steps[0].id, 0],
          ],
        });
        expect(svc(mem()).preview(one(edge)).doneCount, 1);
        expect(
          () => svc(mem()).preview(one(edge.add(const Duration(seconds: 1)))),
          throwsA(
            isA<HandoverException>().having(
              (e) => e.kind,
              'kind',
              HandoverErrorKind.futureTimestamp,
            ),
          ),
        );
      },
    );

    test('clock skew: sender 23 h ahead imports, 25 h ahead is refused', () {
      for (final (hours, ok) in [(23, true), (25, false)]) {
        final ahead = now.add(Duration(hours: hours));
        final a = mem()..progress.markDone(list.steps[0].id, at: ahead);
        final b = mem();
        final code = svc(a, clock: ahead).buildCode();
        if (ok) {
          expect(svc(b).preview(code).doneCount, 1);
        } else {
          expect(() => svc(b).preview(code), throwsA(isA<HandoverException>()));
        }
      }
    });

    test('receiver steps the sender lacks are counted as lost and removed', () {
      final a = mem()..progress.markDone(list.steps[0].id, at: now);
      final b =
          mem()
            ..progress.markDone(list.steps[0].id, at: now)
            ..progress.markDone(list.steps[5].id, at: now)
            ..progress.markDone(list.steps[6].id, at: now);
      final p = svc(b).preview(svc(a).buildCode());
      expect(p.lostCount, 2);
      svc(b).apply(p);
      expect(b.progress.asMap().keys, [list.steps[0].id]);
    });

    test(
      'a doneAt before 1970 builds a code the receiver refuses (finding)',
      () {
        final a =
            mem()
              ..progress.markDone(
                list.steps[0].id,
                at: DateTime.utc(1969, 12, 31),
              );
        final code = svc(a).buildCode(); // encode accepts it ...
        expect(
          () => svc(mem()).preview(code), // ... decode refuses it.
          throwsA(
            isA<HandoverException>().having(
              (e) => e.kind,
              'kind',
              HandoverErrorKind.corrupt,
            ),
          ),
        );
      },
    );

    test(
      'an edition the receiver has no step list for is copied (finding)',
      () {
        final b =
            mem()
              ..profile.save(const ShelterProfile(editionId: 'SR15'))
              ..progress.markDone(list.steps[0].id, at: now);
        final code = rawCode({
          'l': lib,
          'e': 'SK16',
          't': sec(now),
          's': [
            ['sk16.steg1', 0],
          ],
        });
        final p = svc(b).preview(code);
        expect(p.unknownStepCount, 1);
        expect(p.lostCount, 1);
        expect(svc(b).apply(p).editionId, 'SK16');
        expect(b.progress.asMap(), isEmpty);
      },
    );
  });

  group('size (criterion 6)', () {
    int worst(int days, int trials, Random r) {
      var w = 0;
      for (var i = 0; i < trials; i++) {
        final from = now.subtract(Duration(days: days));
        final code = HandoverCodec.encode(
          HandoverPayload(
            libraryVersion: lib,
            editionId: 'SR15',
            constructionYear: 1995,
            steps: [
              for (final s in list.steps)
                ProgressEntry(
                  stepId: s.id,
                  doneAt: from.add(Duration(seconds: r.nextInt(days * 86400))),
                ),
            ],
          ),
        );
        w = max(w, code.length);
      }
      return w;
    }

    test('all 18 steps spread over up to a year stay within 504', () {
      final r = Random(5);
      for (final days in [1, 30, 180, 365]) {
        expect(
          worst(days, 1000, r),
          lessThanOrEqualTo(504),
          reason: '$days days',
        );
      }
    });

    test('spreads of many years exceed 504 but encode still works', () {
      final r = Random(7);
      final w = worst(30 * 365, 2000, r);
      // ignore: avoid_print
      print('worst over 30 years: $w characters');
      expect(w, greaterThan(504)); // documents the finding
      expect(w, lessThanOrEqualTo(560)); // QR version 18, level M
    });
  });

  group('apply atomicity (criterion 7)', () {
    late Directory dir;
    late ShelterDatabase b;
    late Database raw;
    late String path;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('handover_atomic');
      path = '${dir.path}/${ShelterDatabase.fileName}';
      b = ShelterDatabase.openFile(path, clock: () => now);
      raw = sqlite3.open(path);
    });
    tearDown(() {
      raw.close();
      try {
        b.close();
      } catch (_) {}
      dir.deleteSync(recursive: true);
    });

    String codeFromA() {
      final a =
          mem()
            ..profile.save(
              const ShelterProfile(constructionYear: 1995, editionId: 'SR15'),
            )
            ..progress.markDone(list.steps[0].id, at: now);
      return svc(a).buildCode();
    }

    test('failing profile insert restores progress, including junk rows', () {
      b.progress.markDone(
        list.steps[4].id,
        at: DateTime.utc(2026, 1, 1, 0, 0, 0, 123),
      );
      b.progress.markDone('ai.detalj.1', at: now);
      raw.execute(
        "CREATE TRIGGER f BEFORE INSERT ON profile BEGIN SELECT RAISE(ABORT, 'x'); END",
      );
      final before = b.progress.all(), profile = b.profile.read();
      final p = svc(b).preview(codeFromA());
      expect(() => svc(b).apply(p), throwsA(isA<SqliteException>()));
      expect(b.progress.all(), before);
      expect(b.profile.read(), profile);
    });

    test('closed database: apply throws and the file is unchanged', () {
      b.progress.markDone(list.steps[4].id, at: now);
      final p = svc(b).preview(codeFromA());
      b.close();
      expect(() => svc(b).apply(p), throwsA(anything));
      final again = ShelterDatabase.openFile(path, clock: () => now);
      addTearDown(again.close);
      expect(again.progress.asMap().keys, [list.steps[4].id]);
    });

    test('if the restore also fails, B is left half-applied (finding)', () {
      b.profile.save(const ShelterProfile(constructionYear: 2001));
      b.progress.markDone(list.steps[4].id, at: now);
      raw.execute(
        "CREATE TRIGGER f BEFORE UPDATE ON profile BEGIN SELECT RAISE(ABORT, 'x'); END",
      );
      raw.execute(
        "CREATE TRIGGER g BEFORE INSERT ON progress WHEN NEW.step_id = '${list.steps[4].id}' "
        "BEGIN SELECT RAISE(ABORT, 'y'); END",
      );
      final p = svc(b).preview(codeFromA());
      expect(() => svc(b).apply(p), throwsA(isA<SqliteException>()));
      // Expected: progress unchanged. Actual: A's progress, old profile.
      expect(b.progress.asMap().keys, [list.steps[0].id]);
      expect(b.profile.read().constructionYear, 2001);
    });
  });
}
