import '../ai/analyzer.dart';
import '../library/library_models.dart';
import '../library/library_repository.dart';
import '../retrieval/retriever.dart';

// ----------------------------------------------------------------- caps

/// Search caps per thinking level and mode (README §3).
int searchCap(ThinkingLevel level, AnalyzerMode mode) => switch (level) {
  ThinkingLevel.snabb => mode == AnalyzerMode.online ? 3 : 2,
  ThinkingLevel.grundlig => 10,
};

// --------------------------------------------------------------- ledger

/// Every passage retrieved in one `ask`. The citation verifier only
/// accepts citations of passages recorded here.
class RetrievalLedger {
  RetrievalLedger({this.photos = const []});

  /// The photos of this request only. Tools that need the user's photo
  /// (`find_similar_images`) read them here, so no photo outlives its ask.
  final List<AskPhoto> photos;

  final _byChunk = <String, Passage>{};

  void add(Passage p) => _byChunk.putIfAbsent(p.chunkId, () => p);

  final _finds = <String, int>{};
  final _bestRank = <String, int>{};

  /// Records one tool result, best passage first.
  void addResult(List<Passage> found) {
    for (final (i, p) in found.indexed) {
      add(p);
      _finds.update(p.chunkId, (n) => n + 1, ifAbsent: () => 1);
      _bestRank.update(p.chunkId, (r) => i < r ? i : r, ifAbsent: () => i);
    }
  }

  /// All retrieved passages, in retrieval order.
  List<Passage> get passages => List.unmodifiable(_byChunk.values);

  /// The passages in the order they matter when not all of them fit: those
  /// found more than once first, then by their best place in a result, then
  /// in retrieval order.
  List<Passage> get ranked {
    final all = _byChunk.values.indexed.toList();
    int finds(Passage p) => (_finds[p.chunkId] ?? 1) > 1 ? 0 : 1;
    all.sort((a, b) {
      final (i, p) = a;
      final (k, q) = b;
      final byFinds = finds(p).compareTo(finds(q));
      if (byFinds != 0) return byFinds;
      final byRank = (_bestRank[p.chunkId] ?? i).compareTo(
        _bestRank[q.chunkId] ?? k,
      );
      return byRank != 0 ? byRank : i.compareTo(k);
    });
    return [for (final (_, p) in all) p];
  }

  bool get isEmpty => _byChunk.isEmpty;

  /// The passages a citation names: a chunk id (`SR15:7:41#2`) gives that
  /// chunk; a section id (`SR15:7:41`) gives its retrieved chunks. Empty if
  /// nothing matching was retrieved.
  List<Passage> resolve(String citation) {
    final id = cleanId(citation);
    if (id.isEmpty) return const [];
    final exact = _byChunk[id];
    if (exact != null) return [exact];
    if (id.contains('#')) return const [];
    return [
      for (final p in _byChunk.values)
        if (p.sectionId == id) p,
    ];
  }

  static final _idPattern = RegExp(r'''[A-Za-z0-9]+:[^\s\[\]()"'”“„«»,;]+''');

  /// The id inside a citation as models write it: `[SR15:7:41#2]`,
  /// `"SR15:7:41#2"` or `SR15:7:41#2 Skyddsrum SR 15 …` all give
  /// `SR15:7:41#2`. The answer message lists passages as `[id] citation`,
  /// and models often copy the brackets or the title along.
  static String cleanId(String citation) {
    final t = citation.trim();
    final m = _idPattern.firstMatch(t);
    if (m == null) return t;
    return m[0]!.replaceFirst(RegExp(r'[.:]+$'), '');
  }
}

// -------------------------------------------------------- library adapter

/// What `get_section` needs from the library. [RepositorySectionSource]
/// adapts `LibraryRepository`; tests use a fake.
abstract interface class SectionSource {
  LibrarySection? section(String id);
  List<LibraryChunk> chunksOf(String sectionId);

  /// The title of source [sourceId] (e.g. `SR15`), or null.
  String? sourceTitle(String sourceId);
}

class RepositorySectionSource implements SectionSource {
  RepositorySectionSource(this.repository);

  final LibraryRepository repository;

  @override
  LibrarySection? section(String id) => repository.section(id);

  @override
  List<LibraryChunk> chunksOf(String sectionId) =>
      repository.chunksOf(sectionId);

  @override
  String? sourceTitle(String sourceId) => repository.source(sourceId)?.title;
}

// ----------------------------------------------------------------- tools

/// One tool the model can call. `find_similar_images` (Issue #9) is added
/// by implementing this and passing it to `AgentAnalyzer(extraTools: …)`.
abstract class AgentTool {
  ToolSpec get spec;

  /// Whether a call counts toward the search cap.
  bool get countsAsSearch;

  /// Runs the call. Retrieved passages go into [ledger]. Never throws:
  /// problems are reported in the returned JSON (`error`).
  Future<Map<String, Object?>> run(
    Map<String, Object?> args,
    RetrievalLedger ledger,
  );
}

/// `search_library(query)`: keyword (later hybrid) search via [Retriever].
class SearchLibraryTool extends AgentTool {
  SearchLibraryTool(this.retriever, this.sections, {this.hitsPerSearch = 5});

  final Retriever retriever;
  final SectionSource sections;
  final int hitsPerSearch;

  static const name = 'search_library';

  @override
  final spec = const ToolSpec(
    name: name,
    description:
        'Söker i appens bibliotek (SR 15, SK 16, MCF 0197, Om krisen eller '
        'kriget kommer). Ge korta svenska sökord eller ett avsnittsnummer '
        'som "7:41". Returnerar avsnitt med chunkId, sectionId, källa och '
        'sida.',
    parameters: {
      'type': 'object',
      'properties': {
        'query': {'type': 'string', 'description': 'Sökord på svenska.'},
      },
      'required': ['query'],
    },
  );

  @override
  bool get countsAsSearch => true;

  @override
  Future<Map<String, Object?>> run(
    Map<String, Object?> args,
    RetrievalLedger ledger,
  ) async {
    final query = args['query'];
    if (query is! String || query.trim().isEmpty) {
      return {'error': 'query saknas.'};
    }
    final List<SearchHit> hits;
    try {
      hits = await retriever.retrieve(query, limit: hitsPerSearch);
    } catch (e) {
      return {'error': 'Sökningen misslyckades.'};
    }
    final passages = [
      for (final h in hits)
        Passage(
          chunkId: h.chunkId,
          sectionId: h.sectionId,
          sectionTitle: h.sectionTitle,
          sectionNumber: _sectionNumber(h.sectionId),
          sourceId: h.sourceId,
          sourceTitle:
              _safe(() => sections.sourceTitle(h.sourceId)) ?? h.sourceId,
          page: h.printedPageStart,
          pageIndex: h.pageStart,
          text: h.text,
          libraryVersion: h.libraryVersion,
        ),
    ];
    ledger.addResult(passages);
    return {
      'passages': [for (final p in passages) p.toToolJson()],
      if (passages.isEmpty) 'note': 'Inga träffar.',
    };
  }

  String? _sectionNumber(String sectionId) =>
      _safe(() => sections.section(sectionId)?.number);
}

/// `get_section(id)`: a whole section, or a chunk with its neighbours.
class GetSectionTool extends AgentTool {
  GetSectionTool(this.sections, {this.maxChunks = 6});

  final SectionSource sections;

  /// Long sections (SK16:4:14:03 has ~34 chunks) are cut to this many.
  final int maxChunks;

  static const name = 'get_section';

  @override
  final spec = const ToolSpec(
    name: name,
    description:
        'Hämtar texten i ett avsnitt med sectionId (t.ex. "SR15:7:41"), '
        'eller ett chunkId (t.ex. "SR15:7:41#2") med texten runt omkring.',
    parameters: {
      'type': 'object',
      'properties': {
        'id': {'type': 'string', 'description': 'sectionId eller chunkId.'},
      },
      'required': ['id'],
    },
  );

  @override
  bool get countsAsSearch => false;

  @override
  Future<Map<String, Object?>> run(
    Map<String, Object?> args,
    RetrievalLedger ledger,
  ) async {
    final raw = args['id'];
    if (raw is! String || raw.trim().isEmpty) return {'error': 'id saknas.'};
    final id = raw.trim();
    final hash = id.indexOf('#');
    final sectionId = hash < 0 ? id : id.substring(0, hash);
    final section = _safe(() => sections.section(sectionId));
    if (section == null) return {'error': 'Avsnittet finns inte: $id'};
    final chunks = _safe(() => sections.chunksOf(sectionId)) ?? const [];
    var from = 0;
    if (hash >= 0) {
      final at = chunks.indexWhere((c) => c.id == id);
      if (at < 0) return {'error': 'Avsnittet finns inte: $id'};
      from = (at - 1).clamp(0, chunks.length);
    }
    final picked = chunks.skip(from).take(hash >= 0 ? 3 : maxChunks).toList();
    final sourceTitle =
        _safe(() => sections.sourceTitle(section.sourceId)) ?? section.sourceId;
    final passages = [
      for (final c in picked)
        Passage(
          chunkId: c.id,
          sectionId: section.id,
          sectionTitle: section.title,
          sectionNumber: section.number,
          sourceId: section.sourceId,
          sourceTitle: sourceTitle,
          page: c.printedPageStart,
          pageIndex: c.pageStart,
          text: c.text,
          libraryVersion: c.libraryVersion,
        ),
    ];
    ledger.addResult(passages);
    return {
      'sectionId': section.id,
      'title': section.title,
      'passages': [for (final p in passages) p.toToolJson()],
      if (from + picked.length < chunks.length)
        'note':
            'Avsnittet är längre. Hämta ett chunkId (t.ex. '
            '"${section.id}#${from + picked.length + 1}") för resten.',
      if (passages.isEmpty) 'note': 'Avsnittet har ingen egen text.',
    };
  }
}

T? _safe<T>(T? Function() body) {
  try {
    return body();
  } catch (_) {
    return null;
  }
}
