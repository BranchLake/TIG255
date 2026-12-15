/// Short Swedish labels for library sources, used on source chips, the
/// passage view and figure labels.
///
/// Chip format: `<källa> · <avsnitt>`.
/// - Numbered sections use their number: `SR 15 · 7:41`, `SK 16 · 4:14:03`.
/// - Unnumbered sections (MCF0197, OKK) use their printed first page:
///   `MCF0197 · s. 14`.
library;

import '../../library/library.dart';

/// Handbook ids like `SR15` or `SK16` get a space (`SR 15`), as printed on
/// the handbooks. Other ids (`MCF0197`, `OKK`) are shown as they are.
String sourceShortName(String sourceId) {
  if (sourceId == 'MCFU') return 'MCF webb';
  final m = RegExp(r'^([A-Z]+)(\d{1,2})$').firstMatch(sourceId);
  return m == null ? sourceId : '${m.group(1)} ${m.group(2)}';
}

/// The source id of a section id: `SR15:7:41` → `SR15`.
String sourceIdOf(String sectionId) {
  final i = sectionId.indexOf(':');
  return i < 0 ? sectionId : sectionId.substring(0, i);
}

/// `SR 15 · 7:41`, `SK 16 · 4:14:03` or `MCF0197 · s. 14`.
String sectionRef(LibrarySection section) {
  final number = section.number?.trim() ?? '';
  // Web sources have no pages: the section title says where.
  final where = number.isNotEmpty
      ? number
      : hasPage(section.pageStart)
      ? 's. ${section.printedPageStart}'
      : section.title;
  return '${sourceShortName(section.sourceId)} · $where';
}

/// The reference for [sectionId], or only the source's short name when the
/// section isn't in the library.
String sectionRefOrSource(String sectionId, LibrarySection? section) =>
    section == null ? sourceShortName(sourceIdOf(sectionId)) : sectionRef(section);

/// The chip text: `Källa: SR 15 · 7:41`.
String sourceChipLabel(String sectionId, LibrarySection? section) =>
    'Källa: ${sectionRefOrSource(sectionId, section)}';

/// `+1 källa`, `+3 källor`.
String moreSourcesLabel(int count) =>
    count == 1 ? '+1 källa' : '+$count källor';

/// `s. 105–107`, or `s. 14` for one page. Uses the printed page numbers.
String pageRangeLabel(LibrarySection section) {
  if (!hasPage(section.pageStart)) return 'Webbsida, inga sidnummer';
  final start = section.printedPageStart;
  final end = section.printedPageEnd;
  return start == end ? 's. $start' : 's. $start–$end';
}

/// `7:41 Grundutrustning`, or only the title for an unnumbered section.
String sectionHeading(LibrarySection section) {
  final number = section.number?.trim() ?? '';
  return number.isEmpty ? section.title : '$number ${section.title}';
}

/// `Biblioteksbild SK 16 fig. 03.1a` (Figma 2.2b). Tables say `tab.`.
String figureLabel(LibraryFigure figure) {
  final source = sourceShortName(figure.sourceId);
  final number = figure.number?.trim() ?? '';
  if (number.isEmpty) return 'Biblioteksbild $source ${figure.label}';
  final kind = figure.kind == FigureKind.table ? 'tab.' : 'fig.';
  return 'Biblioteksbild $source $kind $number';
}

/// `Biblioteksversion 2026.12.0`.
String libraryVersionLabel(String version) => 'Biblioteksversion $version';
