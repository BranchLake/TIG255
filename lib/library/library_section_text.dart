import 'library_models.dart';
import 'library_repository.dart';

/// A section's text split into its chunks, in order, for a screen that
/// shows one part of a long section (SK16:4:14:03 is about 30 000
/// characters) rather than all of it.
///
/// The parts joined with `\n` are exactly [LibrarySection.text]. A section
/// without text of its own (a heading with sub-sections) has no parts.
class LibrarySectionText {
  LibrarySectionText._(this.section, List<LibraryChunk> parts)
    : parts = List.unmodifiable(parts);

  /// Loads [sectionId], or returns null if there is no such section.
  static LibrarySectionText? load(LibraryRepository repo, String sectionId) {
    final section = repo.section(sectionId);
    if (section == null) return null;
    return LibrarySectionText._(section, repo.chunksOf(sectionId));
  }

  final LibrarySection section;

  /// The chunks of the section, in order.
  final List<LibraryChunk> parts;

  /// True when the section has more than one part, so a screen may want to
  /// show one part at a time.
  bool get isLong => parts.length > 1;

  /// The index in [parts] of the chunk [chunkId] (e.g. a search hit's
  /// `SK16:4:14:03#7`), or -1 if it isn't part of this section.
  int indexOfChunk(String chunkId) => parts.indexWhere((c) => c.id == chunkId);

  /// The index of the first part that covers PDF page [page], or -1.
  int indexOfPage(int page) =>
      parts.indexWhere((c) => c.pageStart <= page && page <= c.pageEnd);

  /// The part with [index] plus up to [context] parts on each side, in
  /// order. Use it to show a hit with some text around it.
  List<LibraryChunk> around(int index, {int context = 1}) {
    if (index < 0 || index >= parts.length) return const [];
    final from = (index - context).clamp(0, parts.length - 1);
    final to = (index + context).clamp(0, parts.length - 1);
    return parts.sublist(from, to + 1);
  }
}
