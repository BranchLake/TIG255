import '../library/library_models.dart';

/// Finds library passages for a query (README §3, Issue #5).
///
/// `KeywordSearch` (FTS5) implements it now. Vector search with
/// EmbeddingGemma 2, and a hybrid retriever that merges both, implement it
/// later; the agent's `search_library` tool (Issue #6) depends only on
/// this interface.
abstract interface class Retriever {
  /// Up to [limit] hits for [query], best first. [sourceIds] limits the
  /// hits to those sources (e.g. `{'SR15', 'MCF0197'}`); null means all.
  /// Never throws for odd input: empty or meaningless queries give `[]`.
  Future<List<SearchHit>> retrieve(
    String query, {
    int limit = 10,
    Set<String>? sourceIds,
  });
}

/// How a hit was found.
enum MatchKind {
  /// The query named the section (`7:41`, `SR15:7:41`). Ranked first.
  sectionReference,

  /// The chunk contains all query terms.
  allTerms,

  /// The chunk contains some of the query terms.
  anyTerm,
}

/// One passage found by a [Retriever]. Points at a chunk, so a citation can
/// be checked against what was actually retrieved.
class SearchHit {
  const SearchHit({
    required this.chunkId,
    required this.chunkSeq,
    required this.sectionId,
    required this.sectionTitle,
    required this.sourceId,
    required this.text,
    required this.snippet,
    required this.pageStart,
    required this.pageEnd,
    this.pageLabelStart,
    this.pageLabelEnd,
    required this.score,
    required this.matchKind,
    required this.libraryVersion,
  });

  /// E.g. `SR15:7:41#2`.
  final String chunkId;

  /// The chunk's row id (`chunks.seq`), for joining with `chunk_vectors`.
  final int chunkSeq;
  final String sectionId;
  final String sectionTitle;
  final String sourceId;

  /// The whole chunk, verbatim.
  final String text;

  /// A short single-line excerpt around the first matching term, with `…`
  /// where it was cut.
  final String snippet;

  /// PDF page index (1-based), for opening the bundled PDF.
  final int pageStart;
  final int pageEnd;

  /// Printed page number when it differs from the index, else null.
  final String? pageLabelStart;
  final String? pageLabelEnd;

  /// Relevance: higher is better. Only comparable within one result list.
  final double score;
  final MatchKind matchKind;
  final String libraryVersion;

  /// The printed first page, for citations.
  String get printedPageStart => printedPage(pageStart, pageLabelStart);
}
