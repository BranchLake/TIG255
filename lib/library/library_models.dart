/// Read-only models of the bundled library package (schema version 1,
/// see `tool/library/README.md`).
///
/// Page numbers: `page*` fields are the PDF page index (1-based), for
/// opening the bundled PDF. `pageLabel*` fields are the printed page number
/// when it differs from the index, otherwise null. Use [printedPage] to get
/// the number a reader sees on the page.
///
/// Every model that can be cited carries the [libraryVersion] it came from,
/// so answers and handovers can be stamped with it (README §3).
library;

/// The printed page number: [label] if the page has one, else [index].
String printedPage(int index, String? label) => label ?? '$index';

/// Web sources have no pages: their page columns are 0.
bool hasPage(int index) => index > 0;

/// One rule set the guide can follow (e.g. SR 15, shelter type 3).
class LibraryEdition {
  const LibraryEdition({
    required this.id,
    required this.title,
    this.issue,
    this.year,
    this.shelterType,
    this.constructionYearFrom,
    this.constructionYearTo,
    this.basis,
  });

  final String id;
  final String title;
  final String? issue;
  final int? year;
  final String? shelterType;
  final int? constructionYearFrom;

  /// Null means open-ended.
  final int? constructionYearTo;

  /// Where the year range comes from, as a citation text.
  final String? basis;
}

/// Whether a source is an edition's own handbook or a supporting document.
enum SourceRole { edition, supporting }

/// One source document in the library.
class LibrarySource {
  const LibrarySource({
    required this.id,
    required this.title,
    required this.publisher,
    this.publicationNumber,
    this.issue,
    required this.year,
    required this.role,
    this.editionId,
    this.url,
    this.assetPath,
    required this.sha256,
    required this.pageCount,
    required this.idPrefix,
    required this.libraryVersion,
    this.isWeb = false,
  });

  final String id;
  final String title;
  final String publisher;
  final String? publicationNumber;
  final String? issue;
  final int year;
  final SourceRole role;

  /// The edition this source is, or null for a supporting source.
  final String? editionId;
  final String? url;

  /// The bundled PDF's asset key (e.g. `officielladokument/….pdf`), or null.
  final String? assetPath;
  final String sha256;
  final int pageCount;
  final String idPrefix;
  final String libraryVersion;

  /// A saved web page, not a PDF: it has no page numbers (every page column
  /// is 0) and no bundled file.
  final bool isWeb;
}

/// The package's manifest: version, editions and sources.
class LibraryManifest {
  LibraryManifest({
    required this.libraryVersion,
    required this.schemaVersion,
    this.buildDate,
    required List<LibraryEdition> editions,
    required List<LibrarySource> sources,
  }) : editions = List.unmodifiable(editions),
       sources = List.unmodifiable(sources);

  /// E.g. `2026.12.0`. Stamped on every answer and handover.
  final String libraryVersion;
  final int schemaVersion;

  /// ISO date (`YYYY-MM-DD`), or null.
  final String? buildDate;
  final List<LibraryEdition> editions;
  final List<LibrarySource> sources;
}

/// A section of a source, e.g. `SR15:7:41` or
/// `MCF0197:iordningstallande:vattenkarl`.
class LibrarySection {
  const LibrarySection({
    required this.id,
    required this.sourceId,
    this.number,
    required this.title,
    required this.level,
    this.parentId,
    required this.ordinal,
    required this.pageStart,
    required this.pageEnd,
    this.pageLabelStart,
    this.pageLabelEnd,
    required this.text,
    required this.sourceTitle,
    this.sourceAssetPath,
    required this.libraryVersion,
  });

  final String id;
  final String sourceId;

  /// The printed section number (e.g. `7:41`), or null if it has none.
  final String? number;
  final String title;

  /// 1 = top level.
  final int level;
  final String? parentId;

  /// Document order across the whole library.
  final int ordinal;
  final int pageStart;
  final int pageEnd;
  final String? pageLabelStart;
  final String? pageLabelEnd;

  /// The section's own text, verbatim with the PDF's line breaks. Without
  /// the heading and without sub-sections. May be empty.
  final String text;

  /// Title of the source document, for citations.
  final String sourceTitle;

  /// The bundled PDF of the source, or null.
  final String? sourceAssetPath;
  final String libraryVersion;

  /// The printed first page, for citations.
  String get printedPageStart => printedPage(pageStart, pageLabelStart);

  /// The printed last page, for citations.
  String get printedPageEnd => printedPage(pageEnd, pageLabelEnd);
}

/// A passage of a section (about 900 characters, whole lines). Search hits
/// and citations point at chunks.
class LibraryChunk {
  const LibraryChunk({
    required this.seq,
    required this.id,
    required this.sectionId,
    required this.ordinal,
    required this.pageStart,
    required this.pageEnd,
    this.pageLabelStart,
    this.pageLabelEnd,
    required this.text,
    required this.libraryVersion,
  });

  /// Row id; also the row id in `chunks_fts` and `chunk_vectors`.
  final int seq;

  /// `<section id>#<n>`, e.g. `SR15:7:41#2`.
  final String id;
  final String sectionId;

  /// 1, 2, … within the section.
  final int ordinal;
  final int pageStart;
  final int pageEnd;
  final String? pageLabelStart;
  final String? pageLabelEnd;
  final String text;
  final String libraryVersion;

  String get printedPageStart => printedPage(pageStart, pageLabelStart);
  String get printedPageEnd => printedPage(pageEnd, pageLabelEnd);
}

enum FigureKind { figure, table }

/// A figure or table with its caption, e.g. `SR15:fig7:43a`.
class LibraryFigure {
  const LibraryFigure({
    required this.id,
    required this.sourceId,
    required this.sectionId,
    required this.kind,
    this.number,
    required this.label,
    this.caption,
    required this.page,
    this.pageLabel,
    this.imagePath,
    this.imageWidth,
    this.imageHeight,
    required this.libraryVersion,
  });

  /// Folder of the package's assets; [imagePath] is relative to it.
  static const assetRoot = 'assets/library/';

  final String id;
  final String sourceId;
  final String sectionId;
  final FigureKind kind;
  final String? number;

  /// As printed, e.g. `Figur 7:43a`.
  final String label;

  /// Verbatim caption, or null.
  final String? caption;
  final int page;
  final String? pageLabel;

  /// Relative to [assetRoot]. Null for tables and for figures whose
  /// graphic could not be cropped.
  final String? imagePath;
  final int? imageWidth;
  final int? imageHeight;
  final String libraryVersion;

  /// The image's asset key, e.g. `assets/library/figures/SR15-fig1-2a.png`,
  /// or null if there is no image.
  String? get assetPath => imagePath == null ? null : '$assetRoot$imagePath';

  String get printedPageNumber => printedPage(page, pageLabel);
}
