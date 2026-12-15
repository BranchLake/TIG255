import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/guide/step_list.dart';
import 'package:sqlite3/sqlite3.dart';

/// The automatic check for Issue #3: the bundled SR 15 step list against
/// the bundled library (`assets/library/library.sqlite`), opened directly
/// on the host.
void main() {
  late StepList list;
  late Database db;

  setUpAll(() {
    list = StepList.fromJsonString(
      File(StepList.sr15AssetPath).readAsStringSync(),
    );
    db = sqlite3.open('assets/library/library.sqlite', mode: OpenMode.readOnly);
  });
  tearDownAll(() => db.close());

  Map<String, Object?>? section(String id) {
    final rows = db.select(
      'SELECT id, source_id, parent_id, ordinal FROM sections WHERE id = ?',
      [id],
    );
    return rows.isEmpty ? null : rows.first;
  }

  /// Every source id in the list: steps, step conditions and notes.
  Map<String, List<String>> allSourceIds() => {
    for (final s in list.steps) ...{
      s.id: s.sourceIds,
      if (s.appliesTo != null) '${s.id} (appliesTo)': s.appliesTo!.sourceIds,
    },
    for (final n in list.notes) n.id: n.sourceIds,
  };

  test('is for edition SR15, and the edition exists in the library', () {
    expect(list.edition, 'SR15');
    expect(
      db.select('SELECT id FROM editions WHERE id = ?', [list.edition]),
      hasLength(1),
    );
  });

  test('libraryVersion matches manifest.json and the database', () {
    final manifest = jsonDecode(
      File('assets/library/manifest.json').readAsStringSync(),
    ) as Map<String, Object?>;
    expect(list.libraryVersion, manifest['library_version']);

    final stored = db.select(
      "SELECT value FROM manifest WHERE key = 'library_version'",
    );
    expect(jsonDecode(stored.single['value'] as String), list.libraryVersion);
  });

  test('every step has at least one source id', () {
    for (final s in list.steps) {
      expect(s.sourceIds, isNotEmpty, reason: s.id);
    }
  });

  test('every source id exists in library.sqlite', () {
    final missing = <String>[];
    allSourceIds().forEach((owner, ids) {
      for (final id in ids) {
        if (section(id) == null) missing.add('$owner: $id');
      }
    });
    expect(missing, isEmpty, reason: 'Okända käll-id:n');
  });

  test(
    'every primary source is an MCF0197 readying step, in document order',
    () {
      var lastOrdinal = -1;
      for (final s in list.steps) {
        final primary = section(s.primarySourceId);
        expect(primary, isNotNull, reason: s.id);
        expect(
          primary!['parent_id'],
          'MCF0197:iordningstallande',
          reason: '${s.id}: primary source ${s.primarySourceId}',
        );
        final ordinal = primary['ordinal'] as int;
        expect(
          ordinal,
          greaterThanOrEqualTo(lastOrdinal),
          reason: '${s.id} is out of MCF0197 document order',
        );
        lastOrdinal = ordinal;
      }
    },
  );

  test('every MCF0197 readying bullet is used by a step or a note', () {
    final children = db
        .select(
          "SELECT id FROM sections WHERE parent_id = "
          "'MCF0197:iordningstallande'",
        )
        .map((r) => r['id'] as String);
    final used = {
      for (final s in list.steps) ...s.sourceIds,
      for (final n in list.notes) ...n.sourceIds,
    };
    expect(children.where((id) => !used.contains(id)), isEmpty);
  });

  test('step, phase and note ids are unique and well-formed', () {
    final ids = [
      ...list.phases.map((p) => p.id),
      ...list.steps.map((s) => s.id),
      ...list.notes.map((n) => n.id),
    ];
    expect(ids.toSet(), hasLength(ids.length));
    final pattern = RegExp(r'^sr15(\.[a-z0-9]+(-[a-z0-9]+)*)+$');
    for (final id in ids) {
      expect(pattern.hasMatch(id), isTrue, reason: id);
    }
  });

  test('dependsOn refers to existing steps and has no cycles', () {
    // fromJson already rejects both; check again on the real asset.
    final ids = list.steps.map((s) => s.id).toSet();
    final graph = {for (final s in list.steps) s.id: s.dependsOn};
    for (final s in list.steps) {
      for (final d in s.dependsOn) {
        expect(ids, contains(d), reason: '${s.id} → $d');
      }
    }
    final done = <String>{};
    final onPath = <String>{};
    bool hasCycle(String id) {
      if (done.contains(id)) return false;
      if (!onPath.add(id)) return true;
      final cyclic = graph[id]!.any(hasCycle);
      onPath.remove(id);
      done.add(id);
      return cyclic;
    }

    expect(ids.where(hasCycle), isEmpty);
  });

  test('every phase has at least one step', () {
    for (final p in list.phases) {
      expect(list.stepsIn(p.id), isNotEmpty, reason: p.id);
    }
  });

  test('no texts claim approval, safety or compliance', () {
    const forbidden = ['godkänd', 'godkänt', 'säker', 'säkert', 'uppfyller'];
    final texts = [
      ...list.phases.map((p) => p.title),
      ...list.steps.map((s) => s.title),
      ...list.steps.map((s) => s.appliesTo?.text).whereType<String>(),
      ...list.notes.map((n) => n.title),
    ];
    for (final t in texts) {
      for (final word in forbidden) {
        expect(t.toLowerCase(), isNot(contains(word)), reason: t);
      }
    }
  });

  test('the review document matches this version of the list', () {
    final review = File('tool/guide/review_steps_sr15.md').readAsStringSync();
    expect(
      review,
      contains('Steglistans version: ${list.version}'),
      reason: 'Kör: python3 -I tool/guide/make_review.py',
    );
    expect(review, contains('Biblioteksversion: ${list.libraryVersion}'));
    for (final s in list.steps) {
      expect(review, contains('`${s.id}`'), reason: s.id);
    }
    // Any content change (title, source, dependsOn, …) changes the
    // checksum, so the review document must be regenerated with it.
    final json = jsonDecode(File(StepList.sr15AssetPath).readAsStringSync());
    expect(
      review,
      contains('Kontrollsumma för steglistan: ${_checksum(json)}'),
      reason:
          'Steglistan har ändrats. Kör: python3 -I tool/guide/make_review.py',
    );
  });

  test('the checksum matches the one in make_review.py', () {
    // Reference values from Python: json.dumps(v, ensure_ascii=False,
    // sort_keys=True, separators=(",", ":")) + FNV-1a 32.
    expect(_checksum({'b': 1, 'a': 'å'}), '9c07d3ff');
    expect(_checksum([]), '741638a5');
  });
}

/// FNV-1a (32 bit) over the canonical JSON of [value]: keys sorted, no
/// whitespace, UTF-8. Must match `checksum` in tool/guide/make_review.py.
String _checksum(Object? value) {
  var h = 0x811c9dc5;
  for (final b in utf8.encode(jsonEncode(_sorted(value)))) {
    h = ((h ^ b) * 0x01000193) & 0xffffffff;
  }
  return h.toRadixString(16).padLeft(8, '0');
}

Object? _sorted(Object? value) => switch (value) {
  Map() => {
    for (final k in value.keys.map((k) => k as String).toList()..sort())
      k: _sorted(value[k]),
  },
  List() => [for (final v in value) _sorted(v)],
  _ => value,
};
