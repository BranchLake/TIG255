import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

import 'library_exception.dart';
import 'library_models.dart';

/// Read-only access to the bundled library package (`library.sqlite`,
/// schema version 1, see `tool/library/README.md`).
///
/// Open the installed package with `LibraryInstaller.openBundled`, or a
/// file directly with [LibraryRepository.openFile] (tests, tools).
///
/// The API is synchronous, like `ShelterDatabase`: the package is small
/// (about 2 MB) and lookups are by primary key. Every method throws a
/// [LibraryException] if the file turns out to be unreadable.
class LibraryRepository {
  LibraryRepository._(this._db, this.manifest);

  /// The schema version this app reads.
  static const supportedSchemaVersion = 1;

  final Database _db;

  /// Version, editions and sources of the package.
  final LibraryManifest manifest;

  late final Map<String, LibrarySource> _sources = {
    for (final s in manifest.sources) s.id: s,
  };

  /// E.g. `2026.12.0`.
  String get libraryVersion => manifest.libraryVersion;

  /// Opens the package at [path] read-only and checks it.
  ///
  /// Throws [LibraryException]: [LibraryErrorKind.missing] if there is no
  /// file, [LibraryErrorKind.corrupt] if it isn't a readable package,
  /// [LibraryErrorKind.unsupportedSchema] for an unknown schema version.
  factory LibraryRepository.openFile(String path) {
    if (!File(path).existsSync()) {
      throw LibraryException(
        LibraryErrorKind.missing,
        cause: 'No file at $path',
      );
    }
    final Database db;
    try {
      db = sqlite3.open(path, mode: OpenMode.readOnly);
    } on SqliteException catch (e) {
      throw LibraryException(LibraryErrorKind.corrupt, cause: e);
    }
    try {
      db.execute('PRAGMA query_only = ON');
      final check = db.select('PRAGMA quick_check');
      if (check.length != 1 || check.first.values.first != 'ok') {
        throw LibraryException(
          LibraryErrorKind.corrupt,
          cause: 'quick_check: ${check.map((r) => r.values.first).toList()}',
        );
      }
      return LibraryRepository._(db, _readManifest(db));
    } on LibraryException {
      db.close();
      rethrow;
    } catch (e) {
      db.close();
      throw LibraryException(LibraryErrorKind.corrupt, cause: e);
    }
  }

  static LibraryManifest _readManifest(Database db) {
    final values = <String, Object?>{
      for (final row in db.select('SELECT key, value FROM manifest'))
        row['key'] as String: jsonDecode(row['value'] as String),
    };
    final schema = values['schema_version'];
    if (schema != supportedSchemaVersion) {
      throw LibraryException(
        LibraryErrorKind.unsupportedSchema,
        cause: 'schema_version $schema',
      );
    }
    final version = values['library_version'];
    if (version is! String || version.isEmpty) {
      throw const LibraryException(
        LibraryErrorKind.corrupt,
        cause: 'manifest has no library_version',
      );
    }
    final editions = [
      for (final r in db.select('SELECT * FROM editions ORDER BY id'))
        LibraryEdition(
          id: r['id'] as String,
          title: r['title'] as String,
          issue: r['issue'] as String?,
          year: r['year'] as int?,
          shelterType: r['shelter_type'] as String?,
          constructionYearFrom: r['construction_year_from'] as int?,
          constructionYearTo: r['construction_year_to'] as int?,
          basis: r['basis'] as String?,
        ),
    ];
    // Sources in the order of the manifest (edition first).
    final order = [
      for (final s in (values['sources'] as List? ?? const []))
        if (s is Map) s['id'],
    ];
    final sources = [
      for (final r in db.select('SELECT * FROM sources'))
        LibrarySource(
          id: r['id'] as String,
          title: r['title'] as String,
          publisher: r['publisher'] as String,
          publicationNumber: r['publication_number'] as String?,
          issue: r['issue'] as String?,
          year: r['year'] as int,
          role: r['role'] == 'edition'
              ? SourceRole.edition
              : SourceRole.supporting,
          editionId: r['edition_id'] as String?,
          url: r['url'] as String?,
          assetPath: r['asset_path'] as String?,
          sha256: r['sha256'] as String,
          pageCount: r['page_count'] as int,
          idPrefix: r['id_prefix'] as String,
          libraryVersion: version,
          isWeb: _hasColumn(r, 'kind') && r['kind'] == 'web',
        ),
    ]..sort((a, b) => _orderIndex(order, a.id) - _orderIndex(order, b.id));
    return LibraryManifest(
      libraryVersion: version,
      schemaVersion: schema as int,
      buildDate: values['build_date'] as String?,
      editions: editions,
      sources: sources,
    );
  }

  static bool _hasColumn(Row r, String name) => r.keys.contains(name);

  static int _orderIndex(List<Object?> order, String id) {
    final i = order.indexOf(id);
    return i < 0 ? order.length : i;
  }

  /// Runs [body], turning SQLite errors into [LibraryException].
  T _guard<T>(T Function() body) {
    try {
      return body();
    } on SqliteException catch (e) {
      throw LibraryException(LibraryErrorKind.corrupt, cause: e);
    }
  }

  // ---------------------------------------------------------------- sources

  /// The source with [id] (e.g. `SR15`), or null.
  LibrarySource? source(String id) => _sources[id];

  // --------------------------------------------------------------- sections

  static const _sectionSql = '''
SELECT s.*, src.title AS source_title, src.asset_path AS source_asset_path
FROM sections s JOIN sources src ON src.id = s.source_id''';

  LibrarySection _section(Row r) => LibrarySection(
    id: r['id'] as String,
    sourceId: r['source_id'] as String,
    number: r['number'] as String?,
    title: r['title'] as String,
    level: r['level'] as int,
    parentId: r['parent_id'] as String?,
    ordinal: r['ordinal'] as int,
    pageStart: r['page_start'] as int,
    pageEnd: r['page_end'] as int,
    pageLabelStart: r['page_label_start'] as String?,
    pageLabelEnd: r['page_label_end'] as String?,
    text: r['text'] as String,
    sourceTitle: r['source_title'] as String,
    sourceAssetPath: r['source_asset_path'] as String?,
    libraryVersion: libraryVersion,
  );

  /// The section with [id] (exact, e.g. `SR15:7:41`), or null.
  LibrarySection? section(String id) => _guard(() {
    final rows = _db.select('$_sectionSql WHERE s.id = ?', [id]);
    return rows.isEmpty ? null : _section(rows.first);
  });

  /// Whether a section with [id] exists.
  bool exists(String sectionId) => _guard(
    () => _db.select('SELECT 1 FROM sections WHERE id = ?', [
      sectionId,
    ]).isNotEmpty,
  );

  /// The direct sub-sections of [id], in document order.
  List<LibrarySection> childrenOf(String id) => _guard(
    () => [
      for (final r in _db.select(
        '$_sectionSql WHERE s.parent_id = ? ORDER BY s.ordinal',
        [id],
      ))
        _section(r),
    ],
  );

  /// All sections of [sourceId] in document order. Empty for an unknown
  /// source.
  List<LibrarySection> sectionsOfSource(String sourceId) => _guard(
    () => [
      for (final r in _db.select(
        '$_sectionSql WHERE s.source_id = ? ORDER BY s.ordinal',
        [sourceId],
      ))
        _section(r),
    ],
  );

  /// Sections that a reference typed by a user names: an id in any case
  /// (`sr15:7:41`), or a printed section number (`7:41`, which can exist
  /// in more than one source). In document order.
  List<LibrarySection> sectionsByReference(String ref) => _guard(
    () => [
      for (final r in _db.select(
        '$_sectionSql WHERE s.id = ?1 COLLATE NOCASE OR s.number = ?1 '
        'COLLATE NOCASE ORDER BY s.ordinal',
        [ref.trim()],
      ))
        _section(r),
    ],
  );

  // ----------------------------------------------------------------- chunks

  LibraryChunk _chunk(Row r) => LibraryChunk(
    seq: r['seq'] as int,
    id: r['id'] as String,
    sectionId: r['section_id'] as String,
    ordinal: r['ordinal'] as int,
    pageStart: r['page_start'] as int,
    pageEnd: r['page_end'] as int,
    pageLabelStart: r['page_label_start'] as String?,
    pageLabelEnd: r['page_label_end'] as String?,
    text: r['text'] as String,
    libraryVersion: libraryVersion,
  );

  /// The chunks of [sectionId] in order. Empty for a section without text.
  /// Joined with `\n` they give the section's [LibrarySection.text].
  List<LibraryChunk> chunksOf(String sectionId) => _guard(
    () => [
      for (final r in _db.select(
        'SELECT * FROM chunks WHERE section_id = ? ORDER BY ordinal',
        [sectionId],
      ))
        _chunk(r),
    ],
  );

  /// The chunk with [id] (e.g. `SR15:7:41#2`), or null.
  LibraryChunk? chunk(String id) => _guard(() {
    final rows = _db.select('SELECT * FROM chunks WHERE id = ?', [id]);
    return rows.isEmpty ? null : _chunk(rows.first);
  });

  /// Low-level FTS5 search over the chunks, for `lib/retrieval/`.
  ///
  /// [matchExpression] must be a valid FTS5 query (build it with
  /// `FtsQuery`, never from raw user text). Ranked with
  /// `bm25(chunks_fts, 1.0, 10.0, 3.0)`: a hit in the section id or title
  /// outranks a hit in running text. [sourceIds] limits the hits to those
  /// sources. Throws [LibraryException] on an invalid expression.
  List<FtsChunkMatch> matchChunks(
    String matchExpression, {
    required int limit,
    Set<String>? sourceIds,
  }) {
    if (limit <= 0 || (sourceIds != null && sourceIds.isEmpty)) return [];
    final params = <Object?>[matchExpression];
    var filter = '';
    if (sourceIds != null) {
      final ids = sourceIds.toList()..sort();
      filter =
          ' AND rowid IN (SELECT c.seq FROM chunks c JOIN sections s '
          'ON s.id = c.section_id WHERE s.source_id IN '
          '(${List.filled(ids.length, '?').join(', ')}))';
      params.addAll(ids);
    }
    params.add(limit);
    return _guard(
      () => [
        for (final r in _db.select('''
SELECT c.*, s.title AS section_title, s.source_id, m.score
FROM (
  SELECT rowid, bm25(chunks_fts, 1.0, 10.0, 3.0) AS score
  FROM chunks_fts WHERE chunks_fts MATCH ?$filter
  ORDER BY score LIMIT ?
) m
JOIN chunks c ON c.seq = m.rowid
JOIN sections s ON s.id = c.section_id
ORDER BY m.score, c.seq''', params))
          FtsChunkMatch(
            chunk: _chunk(r),
            sectionTitle: r['section_title'] as String,
            sourceId: r['source_id'] as String,
            bm25: (r['score'] as num).toDouble(),
          ),
      ],
    );
  }

  // ---------------------------------------------------------------- figures

  LibraryFigure _figure(Row r) => LibraryFigure(
    id: r['id'] as String,
    sourceId: r['source_id'] as String,
    sectionId: r['section_id'] as String,
    kind: r['kind'] == 'table' ? FigureKind.table : FigureKind.figure,
    number: r['number'] as String?,
    label: r['label'] as String,
    caption: r['caption'] as String?,
    page: r['page'] as int,
    pageLabel: r['page_label'] as String?,
    imagePath: r['image_path'] as String?,
    imageWidth: r['image_width'] as int?,
    imageHeight: r['image_height'] as int?,
    libraryVersion: libraryVersion,
  );

  /// The figure or table with [id] (e.g. `SR15:fig7:43a`), or null.
  LibraryFigure? figure(String id) => _guard(() {
    final rows = _db.select('SELECT * FROM figures WHERE id = ?', [id]);
    return rows.isEmpty ? null : _figure(rows.first);
  });

  /// The figures and tables of [sectionId], by page then id.
  List<LibraryFigure> figuresOf(String sectionId) => _guard(
    () => [
      for (final r in _db.select(
        'SELECT * FROM figures WHERE section_id = ? ORDER BY page, rowid',
        [sectionId],
      ))
        _figure(r),
    ],
  );

  /// Every figure and table of every source, in document order: sources as
  /// in the manifest, then by page, then as stored.
  List<LibraryFigure> allFigures() => _guard(() {
    final all = [
      for (final r in _db.select('SELECT * FROM figures ORDER BY page, rowid'))
        _figure(r),
    ];
    final out = <LibraryFigure>[];
    for (final s in manifest.sources) {
      out.addAll(all.where((f) => f.sourceId == s.id));
    }
    // Figures of a source the manifest doesn't list: keep them, at the end.
    final known = manifest.sources.map((s) => s.id).toSet();
    out.addAll(all.where((f) => !known.contains(f.sourceId)));
    return out;
  });

  /// The asset key of [figure]'s image (`assets/library/<image_path>`), or
  /// null if it has none (tables, uncropped figures).
  String? figureAssetPath(LibraryFigure figure) => figure.assetPath;

  /// Closes the database. The object must not be used afterwards.
  void close() => _db.close();
}

/// One FTS5 hit from [LibraryRepository.matchChunks].
class FtsChunkMatch {
  const FtsChunkMatch({
    required this.chunk,
    required this.sectionTitle,
    required this.sourceId,
    required this.bm25,
  });

  final LibraryChunk chunk;
  final String sectionTitle;
  final String sourceId;

  /// SQLite's bm25 value: lower (more negative) is better.
  final double bm25;
}
