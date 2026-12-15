import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/library/library.dart';
import 'package:shelter/retrieval/keyword_search.dart';

void main() {
  late LibraryRepository repo;
  late KeywordSearch search;
  setUpAll(() {
    repo = LibraryRepository.openFile('assets/library/library.sqlite');
    search = KeywordSearch(repo);
  });
  tearDownAll(() => repo.close());

  const cases = <(String, Set<String>)>[
    ('hur stänger man golvbrunnen', {'MCF0197:iordningstallande:golvbrunn', 'SK16:4:14:19', 'SR15:7:22'}),
    ('vem ansvarar för underhållet', {'SR15:2:51', 'MCF0197:underhall', 'SR15:2:5', 'MCF0197:ansvar', 'MCF0197:agarens-skyldigheter'}),
    ('övertrycksmätare', {'SK16:4:14:15'}),
    ('skylt skyddsrum', {'SK16:2:2', 'SR15:7:43'}),
    ('var ska vattnet förvaras', {'MCF0197:iordningstallande:vattenkarl', 'SR15:7:44', 'SR15:7:41', 'MCF0197:forvaring'}),
  ];
  for (final (q, ok) in cases) {
    test('tester query "$q" has an expected section in the top 5', () {
      final ids = search.search(q, limit: 5).map((h) => h.sectionId).toList();
      expect(ids.any(ok.contains), isTrue, reason: '$q -> $ids');
    });
  }

  test('hostile queries never throw', () {
    for (final q in [
      '7:41', '"', '"""', '*', '-', 'OR', 'AND NOT', 'NEAR(', 'NEAR(a b)', '(', ')',
      '😀', 'a' * 500, 'skyddsrum ' * 100, '', '   ', 'och i på att', 'a:b:c', ':',
      '^x', 'col:term', "'; DROP TABLE chunks;--",
    ]) {
      expect(() => search.search(q), returnsNormally, reason: q);
    }
    expect(search.search('och i på att'), isA<List>());
  });

  test('å ä ö are not folded', () {
    final farWord = RegExp(r'(^|[^\p{L}])far([^\p{L}]|$)', unicode: true);
    final far = search.search('far', limit: 100);
    for (final h in far) {
      expect(h.text.toLowerCase(), matches(RegExp(r'far', dotAll: true)));
    }
    // 'far' must never be matched through 'får' alone.
    final viaFar = far.where((h) => !farWord.hasMatch(h.text.toLowerCase()) &&
        !RegExp(r'(^|[^\p{L}])far', unicode: true).hasMatch(h.sectionTitle.toLowerCase()) &&
        !RegExp(r'(^|[^\p{L}])far', unicode: true).hasMatch(h.text.toLowerCase()));
    expect(viaFar.map((h) => '${h.chunkId} ${h.snippet}'), isEmpty);
    final fors = search.search('får', limit: 100);
    expect(fors, isNotEmpty);
    for (final h in fors) {
      expect(h.text.toLowerCase(), contains('får'), reason: h.chunkId);
    }
  });

  test('hits carry the library version', () {
    final hits = search.search('skyddsrum', limit: 10);
    expect(hits, isNotEmpty);
    expect(hits.map((h) => h.libraryVersion).toSet(), {repo.libraryVersion});
  });
}
