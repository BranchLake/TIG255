import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/guide/step_list.dart';
import 'package:sqlite3/sqlite3.dart';

/// Tester's negative checks for Issue #3: take an in-memory copy of the real
/// SR 15 step list (the repo file is never touched), break it in the ways
/// the brief lists, and check that the parser or the library check catches
/// each one.
void main() {
  late String original;
  late Database db;

  setUpAll(() {
    original = File(StepList.sr15AssetPath).readAsStringSync();
    db = sqlite3.open('assets/library/library.sqlite', mode: OpenMode.readOnly);
  });
  tearDownAll(() => db.close());

  /// A fresh, mutable copy of the real list.
  Map<String, Object?> copy() =>
      jsonDecode(original) as Map<String, Object?>;

  Map<String, Object?> step(Map<String, Object?> j, String id) =>
      (j['steps'] as List)
          .cast<Map<String, Object?>>()
          .firstWhere((s) => s['id'] == id);

  Map<String, Object?> note(Map<String, Object?> j, String id) =>
      (j['notes'] as List)
          .cast<Map<String, Object?>>()
          .firstWhere((n) => n['id'] == id);

  void expectRejected(Map<String, Object?> json, Pattern message) {
    expect(
      () => StepList.fromJsonString(jsonEncode(json)),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains(message),
        ),
      ),
    );
  }

  /// Same rule as the repo check: every cited id must be a section in the
  /// library. Returns the unknown ids.
  List<String> unknownSourceIds(StepList list) {
    final ids = <String>{
      for (final s in list.steps) ...s.sourceIds,
      for (final s in list.steps) ...?s.appliesTo?.sourceIds,
      for (final n in list.notes) ...n.sourceIds,
    };
    return [
      for (final id in ids)
        if (db.select('SELECT 1 FROM sections WHERE id = ?', [id]).isEmpty)
          id,
    ];
  }

  test('the unmodified copy parses and passes the library check', () {
    final list = StepList.fromJsonString(jsonEncode(copy()));
    expect(list.steps, hasLength(18));
    expect(list.notes, hasLength(4));
    expect(unknownSourceIds(list), isEmpty);
  });

  group('the library check catches unknown source ids', () {
    test('in a step', () {
      final j = copy();
      (step(j, 'sr15.tomning')['sourceIds'] as List)[1] = 'SK16:4:14:99';
      final list = StepList.fromJsonString(jsonEncode(j));
      expect(unknownSourceIds(list), ['SK16:4:14:99']);
    });

    test('in a step condition', () {
      final j = copy();
      (step(j, 'sr15.pelare')['appliesTo'] as Map)['sourceIds'] = [
        'MCF0197:utrustning:nagra',
      ];
      final list = StepList.fromJsonString(jsonEncode(j));
      expect(unknownSourceIds(list), ['MCF0197:utrustning:nagra']);
    });

    test('in a note', () {
      final j = copy();
      note(j, 'sr15.not.tips')['sourceIds'] = ['MCF0197:tips'];
      final list = StepList.fromJsonString(jsonEncode(j));
      expect(unknownSourceIds(list), ['MCF0197:tips']);
    });
  });

  group('the parser rejects', () {
    test('a step whose sourceIds is empty', () {
      final j = copy();
      step(j, 'sr15.golvbrunn')['sourceIds'] = <String>[];
      expectRejected(j, 'saknar källa');
    });

    test('a step without a sourceIds field', () {
      final j = copy();
      step(j, 'sr15.golvbrunn').remove('sourceIds');
      expectRejected(j, '"sourceIds"');
    });

    test('a blank source id', () {
      final j = copy();
      step(j, 'sr15.golvbrunn')['sourceIds'] = ['  '];
      expectRejected(j, 'får bara innehålla text');
    });

    test('every step stripped of its sources', () {
      final j = copy();
      for (final s in (j['steps'] as List).cast<Map<String, Object?>>()) {
        s['sourceIds'] = <String>[];
      }
      expectRejected(j, 'saknar källa');
    });

    test('a note without sources', () {
      final j = copy();
      note(j, 'sr15.not.avbrott')['sourceIds'] = <String>[];
      expectRejected(j, 'saknar källa');
    });

    test('a condition without sources', () {
      final j = copy();
      (step(j, 'sr15.luftsluss')['appliesTo'] as Map)['sourceIds'] =
          <String>[];
      expectRejected(j, 'saknar källa');
    });

    test('a two-step "Gör först" cycle', () {
      final j = copy();
      step(j, 'sr15.dorrar.ta-fram')['dependsOn'] = ['sr15.luftsluss'];
      expectRejected(j, 'bildar en slinga');
    });

    test('a three-step "Gör först" cycle', () {
      final j = copy();
      // tilluftskanal → aggregat → tomning → tilluftskanal
      step(j, 'sr15.tomning')['dependsOn'] = ['sr15.ventilation.tilluftskanal'];
      expectRejected(j, 'bildar en slinga');
    });

    test('a step that depends on itself', () {
      final j = copy();
      step(j, 'sr15.tomning')['dependsOn'] = ['sr15.tomning'];
      expectRejected(j, 'beror på sig självt');
    });

    test('a dependency on an unknown step', () {
      final j = copy();
      step(j, 'sr15.tomning')['dependsOn'] = ['sr15.finns-inte'];
      expectRejected(j, 'okänt steg');
    });

    test('two steps with the same id', () {
      final j = copy();
      step(j, 'sr15.golvbrunn')['id'] = 'sr15.vattenkarl';
      expectRejected(j, 'förekommer mer än en gång');
    });
  });

  test('parser error messages are Swedish', () {
    final broken = <Map<String, Object?> Function()>[
      () => copy()..remove('edition'),
      () => copy()..['version'] = '1',
      () => copy()..['phases'] = <Object>[],
      () {
        final j = copy();
        step(j, 'sr15.golvbrunn')['sourceIds'] = <String>[];
        return j;
      },
      () {
        final j = copy();
        step(j, 'sr15.golvbrunn')['phaseId'] = 'sr15.fas.okand';
        return j;
      },
    ];
    final english = RegExp(
      r'\b(missing|must|invalid|expected|empty|unknown|duplicate|cycle|'
      r'field|step|phase|source)\b',
      caseSensitive: false,
    );
    for (final make in broken) {
      try {
        StepList.fromJsonString(jsonEncode(make()));
        fail('expected a FormatException');
      } on FormatException catch (e) {
        expect(english.hasMatch(e.message), isFalse, reason: e.message);
      }
    }
    // Not JSON at all.
    expect(
      () => StepList.fromJsonString('{inte json'),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          startsWith('Steglistan är inte giltig JSON'),
        ),
      ),
    );
  });
}
