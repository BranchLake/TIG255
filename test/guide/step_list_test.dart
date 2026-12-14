import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/guide/step_list.dart';

/// Parser tests on small hand-written lists, including bad input.
void main() {
  Map<String, Object?> valid() => {
    'edition': 'SR15',
    'version': 1,
    'libraryVersion': '2026.12.0',
    'phases': [
      {'id': 'p2', 'order': 2, 'title': 'Andra'},
      {'id': 'p1', 'order': 1, 'title': 'Första'},
    ],
    'steps': [
      {
        'id': 's3',
        'phaseId': 'p2',
        'order': 1,
        'title': 'Tredje',
        'sourceIds': ['A:3'],
        'dependsOn': ['s1'],
      },
      {
        'id': 's2',
        'phaseId': 'p1',
        'order': 2,
        'title': 'Andra',
        'sourceIds': ['A:2', 'B:2'],
        'appliesTo': {
          'text': 'Gäller ibland.',
          'sourceIds': ['A:9'],
        },
      },
      {
        'id': 's1',
        'phaseId': 'p1',
        'order': 1,
        'title': 'Första',
        'sourceIds': ['A:1'],
        'dependsOn': [],
      },
    ],
    'notes': [
      {
        'id': 'n1',
        'title': 'Notering',
        'sourceIds': ['A:5'],
      },
      {
        'id': 'n2',
        'phaseId': 'p2',
        'title': 'Fasnotering',
        'sourceIds': ['A:6'],
      },
    ],
  };

  List<Map<String, Object?>> stepsOf(Map<String, Object?> j) =>
      (j['steps'] as List).cast<Map<String, Object?>>();

  void expectBad(Map<String, Object?> json, Pattern message) {
    expect(
      () => StepList.fromJson(json),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains(message),
        ),
      ),
    );
  }

  group('valid input', () {
    test('parses and sorts phases and steps', () {
      final list = StepList.fromJson(valid());
      expect(list.edition, 'SR15');
      expect(list.version, 1);
      expect(list.libraryVersion, '2026.12.0');
      expect(list.phases.map((p) => p.id), ['p1', 'p2']);
      expect(list.steps.map((s) => s.id), ['s1', 's2', 's3']);
      expect(list.stepsIn('p1').map((s) => s.id), ['s1', 's2']);
      expect(list.step('s3')!.dependsOn, ['s1']);
      expect(list.step('s2')!.primarySourceId, 'A:2');
      expect(list.step('s2')!.appliesTo!.text, 'Gäller ibland.');
      expect(list.step('s2')!.appliesTo!.sourceIds, ['A:9']);
      expect(list.step('s1')!.appliesTo, isNull);
      expect(list.step('nope'), isNull);
      expect(list.notesFor(null).map((n) => n.id), ['n1']);
      expect(list.notesFor('p2').map((n) => n.id), ['n2']);
    });

    test('dependsOn and notes are optional', () {
      final j = valid()..remove('notes');
      stepsOf(j).first.remove('dependsOn');
      final list = StepList.fromJson(j);
      expect(list.notes, isEmpty);
      expect(list.step('s3')!.dependsOn, isEmpty);
    });

    test('lists are read-only', () {
      final list = StepList.fromJson(valid());
      expect(() => list.steps.clear(), throwsUnsupportedError);
      expect(() => list.step('s1')!.sourceIds.add('X'), throwsUnsupportedError);
    });

    test('load reads the asset from a bundle', () async {
      final bundle = _MapBundle({'x/steps.json': jsonEncode(valid())});
      final list = await StepList.load(bundle, path: 'x/steps.json');
      expect(list.steps, hasLength(3));
    });
  });

  group('bad input', () {
    test('not JSON', () {
      expect(
        () => StepList.fromJsonString('{nope'),
        throwsA(isA<FormatException>()),
      );
    });

    test('not an object', () {
      expect(() => StepList.fromJson([1, 2]), throwsA(isA<FormatException>()));
      expect(() => StepList.fromJson(null), throwsA(isA<FormatException>()));
    });

    test('missing or wrong top-level fields', () {
      expectBad(valid()..remove('edition'), '"edition"');
      expectBad(valid()..['version'] = '1', '"version"');
      expectBad(valid()..['libraryVersion'] = '', '"libraryVersion"');
      expectBad(valid()..remove('phases'), '"phases"');
      expectBad(valid()..['steps'] = {'a': 1}, '"steps"');
    });

    test('no phases or no steps', () {
      expectBad(valid()..['phases'] = [], 'inga faser');
      expectBad(valid()..['steps'] = [], 'inga steg');
    });

    test('step without source ids', () {
      final j = valid();
      stepsOf(j).first['sourceIds'] = [];
      expectBad(j, 'saknar källa');
      stepsOf(j).first.remove('sourceIds');
      expectBad(j, '"sourceIds"');
    });

    test('source id that is not text', () {
      final j = valid();
      stepsOf(j).first['sourceIds'] = ['A:1', 7];
      expectBad(j, 'bara innehålla text');
    });

    test('appliesTo without source ids', () {
      final j = valid();
      stepsOf(j)[1]['appliesTo'] = {'text': 'Gäller ibland.', 'sourceIds': []};
      expectBad(j, 'saknar källa');
    });

    test('step with a missing title', () {
      final j = valid();
      stepsOf(j).first['title'] = '  ';
      expectBad(j, '"title"');
    });

    test('duplicate step id', () {
      final j = valid();
      stepsOf(j)[1]['id'] = 's3';
      expectBad(j, 'mer än en gång');
    });

    test('step id that clashes with a phase id', () {
      final j = valid();
      stepsOf(j)[1]['id'] = 'p1';
      expectBad(j, 'mer än en gång');
    });

    test('duplicate phase order', () {
      final j = valid();
      (j['phases'] as List).cast<Map<String, Object?>>()[0]['order'] = 1;
      expectBad(j, 'samma ordning');
    });

    test('duplicate step order within a phase', () {
      final j = valid();
      stepsOf(j)[1]['order'] = 1;
      expectBad(j, 'samma ordning');
    });

    test('unknown phase', () {
      final j = valid();
      stepsOf(j).first['phaseId'] = 'p9';
      expectBad(j, 'okänd fas');
    });

    test('note with unknown phase', () {
      final j = valid();
      (j['notes'] as List).cast<Map<String, Object?>>()[1]['phaseId'] = 'p9';
      expectBad(j, 'okänd fas');
    });

    test('unknown dependsOn', () {
      final j = valid();
      stepsOf(j).first['dependsOn'] = ['s9'];
      expectBad(j, 'okänt steg');
    });

    test('step that depends on itself', () {
      final j = valid();
      stepsOf(j).first['dependsOn'] = ['s3'];
      expectBad(j, 'sig självt');
    });

    test('dependsOn cycle', () {
      final j = valid();
      // s3 → s1 (already), s1 → s2, s2 → s3.
      stepsOf(j)[2]['dependsOn'] = ['s2'];
      stepsOf(j)[1]['dependsOn'] = ['s3'];
      expectBad(j, 'slinga');
    });
  });
}

class _MapBundle extends AssetBundle {
  _MapBundle(this.files);

  final Map<String, String> files;

  @override
  Future<ByteData> load(String key) async {
    final text = files[key];
    if (text == null) throw StateError('Asset saknas: $key');
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(text)));
  }

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    final text = files[key];
    if (text == null) throw StateError('Asset saknas: $key');
    return text;
  }
}
