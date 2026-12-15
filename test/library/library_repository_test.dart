import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/guide/step_list.dart';
import 'package:shelter/library/library.dart';
import 'package:sqlite3/sqlite3.dart';

/// Issue #2, app side: the bundled package opened by path on the host.
void main() {
  const dbPath = 'assets/library/library.sqlite';
  late LibraryRepository repo;
  late String manifestVersion;

  setUpAll(() {
    repo = LibraryRepository.openFile(dbPath);
    final manifest = jsonDecode(
      File('assets/library/manifest.json').readAsStringSync(),
    ) as Map<String, Object?>;
    manifestVersion = manifest['library_version'] as String;
  });
  tearDownAll(() => repo.close());

  group('manifest', () {
    test('the version matches manifest.json', () {
      expect(manifestVersion, '2026.12.1');
      expect(repo.libraryVersion, manifestVersion);
      expect(repo.manifest.libraryVersion, manifestVersion);
      expect(repo.manifest.schemaVersion, 1);
    });

    test('has edition SR15 and the five sources, edition first', () {
      expect(repo.manifest.editions.map((e) => e.id), ['SR15']);
      final sr15 = repo.manifest.editions.single;
      expect(sr15.constructionYearFrom, 1992);
      expect(sr15.constructionYearTo, isNull);
      expect(repo.manifest.sources.map((s) => s.id), [
        'SR15',
        'SK16',
        'MCF0197',
        'OKK',
        'MCFU',
      ]);
      expect(repo.manifest.sources.first.role, SourceRole.edition);
    });

    test('every source has a bundled PDF that exists on disk', () {
      for (final s in repo.manifest.sources) {
        if (s.isWeb) {
          // A web page: no bundled file and no pages.
          expect(s.assetPath, isNull, reason: s.id);
        } else {
          expect(s.assetPath, isNotNull, reason: s.id);
          expect(File(s.assetPath!).existsSync(), isTrue, reason: s.assetPath);
        }
        expect(s.libraryVersion, manifestVersion);
        expect(repo.source(s.id), same(s));
      }
      expect(repo.source('NOPE'), isNull);
    });
  });

  group('section(id)', () {
    test('SR15:7:41', () {
      final s = repo.section('SR15:7:41')!;
      expect(s.title, 'Grundutrustning');
      expect(s.number, '7:41');
      expect(s.sourceId, 'SR15');
      expect(s.parentId, 'SR15:7:4');
      expect((s.pageStart, s.pageEnd), (105, 107));
      expect(s.pageLabelStart, isNull);
      expect(s.printedPageStart, '105');
      expect(s.sourceTitle, 'Skyddsrum SR 15 – Handbok');
      expect(
        s.sourceAssetPath,
        'officielladokument/typ-3-skyddsrum-sr-15-handbok.pdf',
      );
      expect(s.text, isNotEmpty);
      expect(s.libraryVersion, manifestVersion);
    });

    test('MCF0197:iordningstallande:vattenkarl', () {
      final s = repo.section('MCF0197:iordningstallande:vattenkarl')!;
      expect(s.title, 'Fyll upp vattenkärlen.');
      expect(s.number, isNull);
      expect(s.parentId, 'MCF0197:iordningstallande');
      expect((s.pageStart, s.pageEnd), (14, 14));
      expect(s.sourceId, 'MCF0197');
    });

    test('SK16:4:14:03 has printed page labels', () {
      final s = repo.section('SK16:4:14:03')!;
      expect(s.title, 'Skyddsdörr');
      expect((s.pageStart, s.pageEnd), (34, 55));
      expect((s.pageLabelStart, s.pageLabelEnd), ('32', '53'));
      expect(s.printedPageStart, '32');
      expect(s.printedPageEnd, '53');
      expect(s.text.length, greaterThan(20000));
    });

    test('OKK:skyddsrum', () {
      final s = repo.section('OKK:skyddsrum')!;
      expect(s.title, 'Skyddsrum');
      expect((s.pageStart, s.pageEnd), (20, 21));
      expect(s.sourceTitle, 'Om krisen eller kriget kommer');
    });

    test('an unknown id returns null', () {
      expect(repo.section('SR15:99:99'), isNull);
      expect(repo.section(''), isNull);
      expect(repo.section('sr15:7:41'), isNull, reason: 'ids are exact');
      expect(repo.exists('SR15:99:99'), isFalse);
      expect(repo.exists('SR15:7:41'), isTrue);
    });

    test('sectionsByReference finds ids in any case and printed numbers', () {
      expect(repo.sectionsByReference('sr15:7:41').map((s) => s.id), [
        'SR15:7:41',
      ]);
      expect(repo.sectionsByReference('7:41').map((s) => s.id), ['SR15:7:41']);
      // 2:1 exists in both SR 15 and SK 16.
      expect(repo.sectionsByReference('2:1').map((s) => s.sourceId).toSet(), {
        'SR15',
        'SK16',
      });
      expect(repo.sectionsByReference('99:99'), isEmpty);
    });
  });

  group('children and chunks', () {
    test('sectionsOfSource lists a source in document order', () {
      final all = repo.sectionsOfSource('MCF0197');
      expect(all, isNotEmpty);
      expect(all.every((s) => s.sourceId == 'MCF0197'), isTrue);
      final ordinals = all.map((s) => s.ordinal).toList();
      expect(ordinals, [...ordinals]..sort());
      expect(repo.sectionsOfSource('NOPE'), isEmpty);
    });

    test('childrenOf lists sub-sections in document order', () {
      final children = repo.childrenOf('MCF0197:iordningstallande');
      expect(children.map((s) => s.id.split(':').last), [
        'tomning',
        'fredsinredning',
        'in-och-utrymningsvagar',
        'skyddsrumsdorrar',
        'montera-utrustning',
        'elcentral',
        'vattenkarl',
        'golvbrunn',
        'toalettutrymmen',
        'ritning',
        'tathet',
        'avbrott',
        'tips',
      ]);
      expect(repo.childrenOf('SR15:7:41'), isEmpty);
    });

    test('chunksOf gives the section text in order', () {
      final s = repo.section('SR15:7:41')!;
      final chunks = repo.chunksOf(s.id);
      expect(chunks, isNotEmpty);
      expect(chunks.map((c) => c.ordinal), [
        for (var i = 1; i <= chunks.length; i++) i,
      ]);
      expect(chunks.first.id, 'SR15:7:41#1');
      expect(chunks.map((c) => c.text).join('\n'), s.text);
      expect(chunks.every((c) => c.libraryVersion == manifestVersion), isTrue);
      expect(repo.chunk('SR15:7:41#1')!.text, chunks.first.text);
      expect(repo.chunk('SR15:7:41#999'), isNull);
      expect(repo.chunksOf('SR15:99:99'), isEmpty);
    });
  });

  group('figures', () {
    test('figure(id) and figuresOf(section)', () {
      final f = repo.figure('SR15:fig7:43a')!;
      expect(f.sectionId, 'SR15:7:43');
      expect(f.kind, FigureKind.figure);
      expect(f.page, 109);
      expect(f.libraryVersion, manifestVersion);
      expect(
        repo.figureAssetPath(f),
        'assets/library/figures/SR15-fig7-43a.jpg',
      );
      expect(repo.figuresOf('SR15:7:43').map((f) => f.id), contains(f.id));
      expect(repo.figure('SR15:fig99'), isNull);
    });

    test('tables have no image', () {
      final t = repo.figure('SR15:tab1:2a')!;
      expect(t.kind, FigureKind.table);
      expect(repo.figureAssetPath(t), isNull);
    });

    test('every figure resolves, and every image is a file on disk', () {
      final raw = sqlite3.open(dbPath, mode: OpenMode.readOnly);
      addTearDown(raw.close);
      final ids = [
        for (final r in raw.select('SELECT id FROM figures')) r['id'] as String,
      ];
      expect(ids, hasLength(214));
      var images = 0;
      for (final id in ids) {
        final f = repo.figure(id);
        expect(f, isNotNull, reason: id);
        expect(repo.exists(f!.sectionId), isTrue, reason: id);
        final path = repo.figureAssetPath(f);
        if (path == null) continue;
        images++;
        expect(path, startsWith('assets/library/figures/'));
        expect(File(path).existsSync(), isTrue, reason: '$id → $path');
      }
      expect(images, 177);
    });
  });

  test('every source id in the SR 15 step list resolves', () {
    final list = StepList.fromJsonString(
      File(StepList.sr15AssetPath).readAsStringSync(),
    );
    final ids = <String>{
      for (final s in list.steps) ...[
        ...s.sourceIds,
        ...?s.appliesTo?.sourceIds,
      ],
      for (final n in list.notes) ...n.sourceIds,
    };
    expect(ids, isNotEmpty);
    for (final id in ids) {
      final s = repo.section(id);
      expect(s, isNotNull, reason: id);
      expect(s!.libraryVersion, manifestVersion);
      expect(repo.source(s.sourceId)?.assetPath, isNotNull, reason: id);
    }
    expect(list.libraryVersion, repo.libraryVersion);
  });

  group('LibrarySectionText', () {
    test('splits a long section into its chunks', () {
      final t = LibrarySectionText.load(repo, 'SK16:4:14:03')!;
      expect(t.isLong, isTrue);
      expect(t.parts, hasLength(31));
      expect(t.parts.map((c) => c.text).join('\n'), t.section.text);
      expect(t.indexOfChunk('SK16:4:14:03#7'), 6);
      expect(t.indexOfChunk('SR15:7:41#1'), -1);
      expect(t.indexOfPage(34), 0);
      final i41 = t.indexOfPage(41);
      expect(t.parts[i41].pageStart, lessThanOrEqualTo(41));
      expect(t.parts[i41].pageEnd, greaterThanOrEqualTo(41));
      expect(t.parts.take(i41).every((c) => c.pageEnd < 41), isTrue);
      expect(t.indexOfPage(1), -1);
      expect(t.around(6).map((c) => c.ordinal), [6, 7, 8]);
      expect(t.around(0).map((c) => c.ordinal), [1, 2]);
      expect(t.around(30, context: 2).map((c) => c.ordinal), [29, 30, 31]);
      expect(t.around(99), isEmpty);
    });

    test('a heading without text has no parts; unknown ids give null', () {
      final t = LibrarySectionText.load(repo, 'SR15:7:4')!;
      expect(t.parts, isEmpty);
      expect(t.isLong, isFalse);
      expect(LibrarySectionText.load(repo, 'SR15:99:99'), isNull);
    });
  });

  group('errors', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('library_err_'));
    tearDown(() => tmp.deleteSync(recursive: true));

    Matcher throwsLibrary(LibraryErrorKind kind) => throwsA(
      isA<LibraryException>()
          .having((e) => e.kind, 'kind', kind)
          .having(
            (e) => e.message,
            'message',
            'Biblioteket kunde inte öppnas.',
          ),
    );

    test('a missing file', () {
      expect(
        () => LibraryRepository.openFile('${tmp.path}/nope.sqlite'),
        throwsLibrary(LibraryErrorKind.missing),
      );
    });

    test('a file that is not a database', () {
      final f = File('${tmp.path}/junk.sqlite')
        ..writeAsStringSync('inte en databas ' * 200);
      expect(
        () => LibraryRepository.openFile(f.path),
        throwsLibrary(LibraryErrorKind.corrupt),
      );
    });

    test('a truncated package', () {
      final bytes = File(dbPath).readAsBytesSync();
      final f = File('${tmp.path}/half.sqlite')
        ..writeAsBytesSync(bytes.sublist(0, bytes.length ~/ 2));
      expect(
        () => LibraryRepository.openFile(f.path),
        throwsLibrary(LibraryErrorKind.corrupt),
      );
    });

    test('an empty SQLite file without the library tables', () {
      final path = '${tmp.path}/empty.sqlite';
      sqlite3.open(path)
        ..execute('CREATE TABLE x (y)')
        ..close();
      expect(
        () => LibraryRepository.openFile(path),
        throwsLibrary(LibraryErrorKind.corrupt),
      );
    });

    test('an unknown schema version', () {
      final path = '${tmp.path}/v2.sqlite';
      File(dbPath).copySync(path);
      sqlite3.open(path)
        ..execute(
          "UPDATE manifest SET value = '2' WHERE key = 'schema_version'",
        )
        ..close();
      expect(
        () => LibraryRepository.openFile(path),
        throwsLibrary(LibraryErrorKind.unsupportedSchema),
      );
    });

    test('opens a write-protected file (read-only mode)', () {
      final path = '${tmp.path}/ro.sqlite';
      File(dbPath).copySync(path);
      Process.runSync('chmod', ['444', path]);
      final r = LibraryRepository.openFile(path);
      addTearDown(r.close);
      expect(r.section('SR15:7:41'), isNotNull);
    }, skip: Platform.isWindows);
  });
}
