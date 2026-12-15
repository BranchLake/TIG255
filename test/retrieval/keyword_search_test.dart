import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/library/library.dart';
import 'package:shelter/retrieval/keyword_search.dart';
import 'package:shelter/retrieval/retriever.dart';

/// Issue #5 (keyword part), against the real bundled package.
void main() {
  late LibraryRepository repo;
  late KeywordSearch search;

  setUpAll(() {
    repo = LibraryRepository.openFile('assets/library/library.sqlite');
    search = KeywordSearch(repo);
  });
  tearDownAll(() => repo.close());

  /// Done when: 10+ hand-written queries return the expected section in the
  /// top 5. Each expectation was checked against the section text.
  const cases = <(String query, String expected)>[
    ('7:41', 'SR15:7:41'),
    ('gastät dörr', 'SK16:4:14:04'),
    ('övertrycksventil', 'SK16:4:14:05'),
    ('vattenkärl', 'MCF0197:iordningstallande:vattenkarl'),
    ('golvbrunn', 'MCF0197:iordningstallande:golvbrunn'),
    ('skyddsfilter', 'SK16:4:14:13'),
    ('reservutgång', 'SK16:4:14:08'),
    ('iordningställande två dygn', 'SR15:9:11'),
    ('skyddsdörr', 'SK16:4:14:03'),
    ('luftsluss', 'SK16:4:14:02'),
    ('toalett', 'MCF0197:iordningstallande:toalettutrymmen'),
    ('förvaring av utrustning', 'SR15:7:44'),
    ('SR15:7:41', 'SR15:7:41'),
    ('Hur fyller jag vattenkärlen?', 'MCF0197:iordningstallande:vattenkarl'),
    ('4:14:03', 'SK16:4:14:03'),
    ('9:31a', 'SR15:9:31a'),
  ];

  test('hand-written queries hit the expected section in the top 5', () {
    final table = StringBuffer()
      ..writeln('| query | expected | rank | top 5 sections |')
      ..writeln('|---|---|---|---|');
    final misses = <String>[];
    for (final (query, expected) in cases) {
      final top = search.search(query, limit: 5);
      final ids = top.map((h) => h.sectionId).toList();
      final rank = ids.indexOf(expected) + 1;
      if (rank == 0) misses.add('$query → $expected, got $ids');
      table.writeln(
        '| $query | $expected | ${rank == 0 ? '–' : rank} | '
        '${ids.join(', ')} |',
      );
    }
    // ignore: avoid_print
    print(table);
    expect(misses, isEmpty);
    expect(cases.length, greaterThanOrEqualTo(10));
  });

  group('section references', () {
    test('"7:41" ranks the section itself first', () {
      final hits = search.search('7:41');
      expect(hits.first.sectionId, 'SR15:7:41');
      expect(hits.first.chunkId, 'SR15:7:41#1');
      expect(hits.first.matchKind, MatchKind.sectionReference);
      // 7:4 and the table 7:41a are not section 7:41.
      expect(hits.first.score, greaterThan(hits.last.score));
    });

    test('a full id in any case ranks first', () {
      expect(search.search('sr15:7:41').first.sectionId, 'SR15:7:41');
      expect(
        search.search('MCF0197:iordningstallande:golvbrunn').first.sectionId,
        'MCF0197:iordningstallande:golvbrunn',
      );
    });

    test('a number shared by two sources gives both first', () {
      final hits = search.search('2:1', limit: 5);
      expect(hits.take(2).map((h) => h.sourceId).toSet(), {'SR15', 'SK16'});
      expect(
        hits.take(2).every((h) => h.matchKind == MatchKind.sectionReference),
        isTrue,
      );
    });

    test('a reference to an unknown section does not throw', () {
      expect(() => search.search('99:99'), returnsNormally);
      expect(() => search.search('SR15:7:4'), returnsNormally);
    });
  });

  group('AND, then OR', () {
    test('all-terms hits come before any-term hits', () {
      final hits = search.search('vattenkärl qqzzxx', limit: 5);
      expect(hits, isNotEmpty);
      expect(hits.every((h) => h.matchKind == MatchKind.anyTerm), isTrue);
      expect(hits.first.sectionId, 'MCF0197:iordningstallande:vattenkarl');
    });

    test('OR fills up to the limit without duplicates', () {
      final hits = search.search('förvaring av utrustning', limit: 10);
      expect(hits, hasLength(10));
      expect(hits.first.matchKind, MatchKind.allTerms);
      expect(hits.last.matchKind, MatchKind.anyTerm);
      expect(hits.map((h) => h.chunkId).toSet(), hasLength(10));
      final kinds = hits.map((h) => h.matchKind.index).toList();
      expect(kinds, [...kinds]..sort());
    });

    test('limit is respected', () {
      expect(search.search('skyddsrum', limit: 3), hasLength(3));
      expect(search.search('skyddsrum', limit: 0), isEmpty);
      expect(search.search('skyddsrum', limit: -5), isEmpty);
      expect(
        search.search('skyddsrum', limit: 100000).length,
        lessThanOrEqualTo(KeywordSearch.maxLimit),
      );
    });
  });

  test('sourceIds limits the hits', () {
    final hits = search.search('vattenkärl', sourceIds: {'SR15'});
    expect(hits, isNotEmpty);
    expect(hits.every((h) => h.sourceId == 'SR15'), isTrue);
    expect(search.search('skyddsdörr', sourceIds: {}), isEmpty);
    expect(
      search.search('7:41', sourceIds: {'SK16'}).map((h) => h.sourceId),
      everyElement('SK16'),
    );
  });

  test('hits carry the passage, pages and library version', () {
    final hit = search.search('skyddsdörr').first;
    final chunk = repo.chunk(hit.chunkId)!;
    expect(hit.text, chunk.text);
    expect(hit.chunkSeq, chunk.seq);
    expect(hit.sectionTitle, 'Skyddsdörr');
    expect(hit.sourceId, 'SK16');
    expect(hit.pageStart, chunk.pageStart);
    expect(hit.pageLabelStart, chunk.pageLabelStart);
    expect(hit.printedPageStart, chunk.pageLabelStart);
    expect(hit.libraryVersion, '2026.12.1');
    expect(hit.snippet, isNotEmpty);
    expect(
      hit.snippet.length,
      lessThanOrEqualTo(KeywordSearch.snippetLength + 2),
    );
    expect(hit.snippet, isNot(contains('\n')));
  });

  test('snippet starts near the first matching word', () {
    final text =
        '${'Inledande text. ' * 30}Vattenkärlen ska fyllas. '
        '${'Mer text efteråt. ' * 30}';
    final s = KeywordSearch.snippet(text, ['vattenkärl']);
    expect(s, startsWith('…'));
    expect(s, endsWith('…'));
    expect(s, contains('Vattenkärlen ska fyllas.'));
    expect(KeywordSearch.snippet('Kort text.', ['x']), 'Kort text.');
  });

  test('odd input never throws', () async {
    final inputs = [
      '',
      '   ',
      '?!.,;',
      '"',
      '""',
      '*',
      ':',
      '7:',
      ':41',
      '7:41)',
      'a:b:c',
      'AND',
      'OR NOT NEAR',
      'NEAR(dörr luft, 3)',
      'text:dörr',
      "'; DROP TABLE chunks; --",
      'och i på',
      '🙂 skyddsrum 🙂',
      'İstanbul ǅ ß',
      'x' * 5000,
      List.generate(300, (i) => 'ord$i dörr').join(' '),
    ];
    for (final input in inputs) {
      expect(() => search.search(input), returnsNormally, reason: input);
      final hits = await search.retrieve(input, limit: 5);
      expect(hits.length, lessThanOrEqualTo(5), reason: input);
    }
    expect(search.search(''), isEmpty);
    expect(search.search('?!.,;'), isEmpty);
  });

  test('KeywordSearch is a Retriever', () async {
    final Retriever r = search;
    final hits = await r.retrieve('luftsluss', limit: 5);
    // The MCF web page ("Luftsluss/ gasfång") also matches and may rank first.
    expect(hits.map((h) => h.sectionId), contains('SK16:4:14:02'));
  });
}
