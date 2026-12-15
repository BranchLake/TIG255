import '../library/library_models.dart';
import '../library/library_repository.dart';
import 'fts_query.dart';
import 'retriever.dart';

/// Keyword search over the library's chunks with SQLite FTS5 (Issue #5).
///
/// Ranking:
/// 1. Sections the query names directly (`7:41`, `SR15:7:41`): their first
///    chunk, in document order.
/// 2. Chunks that contain all query terms, by bm25.
/// 3. If that gives fewer than `limit` hits: chunks that contain any of the
///    terms, by bm25, without duplicates.
///
/// See [FtsQuery] for how the text is turned into FTS5 expressions.
class KeywordSearch implements Retriever {
  KeywordSearch(this.repository);

  final LibraryRepository repository;

  /// Upper bound for `limit`, to keep result lists bounded.
  static const maxLimit = 100;

  /// About this many characters of text go into [SearchHit.snippet].
  static const snippetLength = 200;

  @override
  Future<List<SearchHit>> retrieve(
    String query, {
    int limit = 10,
    Set<String>? sourceIds,
  }) async => search(query, limit: limit, sourceIds: sourceIds);

  /// Up to [limit] hits for [query], best first. See the class comment.
  /// Never throws for odd input; a library that can't be read throws a
  /// `LibraryException`.
  List<SearchHit> search(
    String query, {
    int limit = 10,
    Set<String>? sourceIds,
  }) {
    final max = limit.clamp(0, maxLimit);
    final q = FtsQuery.parse(query);
    if (max == 0 || q.isEmpty) return const [];
    if (sourceIds != null && sourceIds.isEmpty) return const [];

    final terms = [for (final t in q.searchTokens) t.text];

    // 1. Sections named in the query.
    final direct = <LibraryChunk, LibrarySection>{};
    for (final ref in q.references) {
      for (final section in repository.sectionsByReference(ref)) {
        if (sourceIds != null && !sourceIds.contains(section.sourceId)) {
          continue;
        }
        final chunks = repository.chunksOf(section.id);
        if (chunks.isNotEmpty) direct[chunks.first] = section;
      }
    }

    // 2. All terms, then 3. any term.
    final all = repository.matchChunks(
      q.stemmedAllTermsExpression!,
      limit: max + direct.length,
      sourceIds: sourceIds,
    );
    final seen = {
      for (final c in direct.keys) c.id,
      for (final m in all) m.chunk.id,
    };
    final any = seen.length < max && q.stemmedAnyTermExpression != null
        ? repository.matchChunks(
            q.stemmedAnyTermExpression!,
            limit: max + seen.length,
            sourceIds: sourceIds,
          )
        : const <FtsChunkMatch>[];

    final best = [...all, ...any].fold<double>(0, (b, m) {
      final s = -m.bm25;
      return s > b ? s : b;
    });

    final hits = <SearchHit>[];
    final added = <String>{};
    void add(SearchHit hit) {
      if (hits.length < max && added.add(hit.chunkId)) hits.add(hit);
    }

    direct.forEach((chunk, section) {
      add(
        _hit(
          chunk,
          sectionTitle: section.title,
          sourceId: section.sourceId,
          score: best + 1,
          kind: MatchKind.sectionReference,
          terms: terms,
        ),
      );
    });
    for (final m in all) {
      add(_fromMatch(m, MatchKind.allTerms, terms));
    }
    for (final m in any) {
      add(_fromMatch(m, MatchKind.anyTerm, terms));
    }
    return List.unmodifiable(hits);
  }

  SearchHit _fromMatch(FtsChunkMatch m, MatchKind kind, List<String> terms) =>
      _hit(
        m.chunk,
        sectionTitle: m.sectionTitle,
        sourceId: m.sourceId,
        score: -m.bm25,
        kind: kind,
        terms: terms,
      );

  SearchHit _hit(
    LibraryChunk chunk, {
    required String sectionTitle,
    required String sourceId,
    required double score,
    required MatchKind kind,
    required List<String> terms,
  }) => SearchHit(
    chunkId: chunk.id,
    chunkSeq: chunk.seq,
    sectionId: chunk.sectionId,
    sectionTitle: sectionTitle,
    sourceId: sourceId,
    text: chunk.text,
    snippet: snippet(chunk.text, terms),
    pageStart: chunk.pageStart,
    pageEnd: chunk.pageEnd,
    pageLabelStart: chunk.pageLabelStart,
    pageLabelEnd: chunk.pageLabelEnd,
    score: score,
    matchKind: kind,
    libraryVersion: chunk.libraryVersion,
  );

  /// A single-line excerpt of [text] of about [length] characters, starting
  /// a little before the first word that begins with one of [terms]
  /// (lower-case). `…` marks a cut.
  static String snippet(
    String text,
    List<String> terms, {
    int length = snippetLength,
  }) {
    final flat = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (flat.length <= length) return flat;
    final lower = flat.toLowerCase();
    var at = -1;
    if (lower.length == flat.length) {
      for (final term in terms) {
        final i = _wordStart(lower, term);
        if (i >= 0 && (at < 0 || i < at)) at = i;
      }
    }
    var start = at < 0 ? 0 : (at - length ~/ 4).clamp(0, flat.length);
    var end = (start + length).clamp(0, flat.length);
    if (end == flat.length) start = (end - length).clamp(0, flat.length);
    // Don't cut words in half.
    if (start > 0) {
      final space = flat.indexOf(' ', start);
      if (space >= 0 && space < (at < 0 ? end : at)) start = space + 1;
    }
    if (end < flat.length) {
      final space = flat.lastIndexOf(' ', end);
      if (space > start) end = space;
    }
    return '${start > 0 ? '…' : ''}${flat.substring(start, end)}'
        '${end < flat.length ? '…' : ''}';
  }

  /// Index of the first word in [lower] that starts with [term], or -1.
  static int _wordStart(String lower, String term) {
    var i = lower.indexOf(term);
    while (i >= 0) {
      if (i == 0 || !_isWordChar(lower.codeUnitAt(i - 1))) return i;
      i = lower.indexOf(term, i + 1);
    }
    return -1;
  }

  static final _wordChar = RegExp(r'[\p{L}\p{N}]', unicode: true);
  static bool _isWordChar(int codeUnit) =>
      _wordChar.hasMatch(String.fromCharCode(codeUnit));
}
