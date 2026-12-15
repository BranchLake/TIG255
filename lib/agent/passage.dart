/// A library passage the agent retrieved in this session: one chunk, with
/// everything a citation needs (README §3).
class Passage {
  const Passage({
    required this.chunkId,
    required this.sectionId,
    required this.sectionTitle,
    this.sectionNumber,
    required this.sourceId,
    required this.sourceTitle,
    required this.page,
    required this.pageIndex,
    required this.text,
    required this.libraryVersion,
  });

  /// E.g. `SR15:7:41#2`.
  final String chunkId;
  final String sectionId;
  final String sectionTitle;

  /// Printed section number (`7:41`), or null.
  final String? sectionNumber;
  final String sourceId;
  final String sourceTitle;

  /// Printed page number, for the citation text.
  final String page;

  /// PDF page index (1-based), for opening the bundled PDF.
  final int pageIndex;

  /// The chunk text, verbatim.
  final String text;
  final String libraryVersion;

  /// Swedish citation, e.g. `Skyddsrum SR 15 – Handbok, 7:41 Grundutrustning, s. 105`.
  String get citation =>
      '$sourceTitle, ${sectionNumber == null ? '' : '$sectionNumber '}'
      '$sectionTitle${hasPage ? ', s. $page' : ''}';

  /// False for web sources (MCFU): every page column is 0 and there is no
  /// printed page to cite.
  bool get hasPage => pageIndex > 0;

  /// The form sent to the model in tool results.
  Map<String, Object?> toToolJson() => {
    'chunkId': chunkId,
    'sectionId': sectionId,
    'sectionTitle': sectionTitle,
    'source': sourceTitle,
    if (hasPage) 'page': page,
    'libraryVersion': libraryVersion,
    'text': text,
  };
}
