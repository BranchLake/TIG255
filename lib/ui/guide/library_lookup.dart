import 'package:flutter/foundation.dart';

import '../../library/library.dart';

/// Library reads for the guide screens that never throw: a broken or
/// missing section gives null or an empty list, so a screen still renders.
extension SafeLibraryLookup on LibraryRepository {
  LibrarySection? sectionOrNull(String id) {
    try {
      return section(id);
    } catch (e) {
      debugPrint('Could not read section $id: $e');
      return null;
    }
  }

  List<LibraryFigure> figuresOrEmpty(String sectionId) {
    try {
      return figuresOf(sectionId);
    } catch (e) {
      debugPrint('Could not read figures of $sectionId: $e');
      return const [];
    }
  }

  LibrarySectionText? sectionTextOrNull(String id) {
    try {
      return LibrarySectionText.load(this, id);
    } catch (e) {
      debugPrint('Could not read the text of $id: $e');
      return null;
    }
  }

  /// The first figure with an image among [sectionIds], in their order.
  LibraryFigure? firstFigureWithImage(Iterable<String> sectionIds) {
    for (final id in sectionIds) {
      for (final f in figuresOrEmpty(id)) {
        if (f.assetPath != null) return f;
      }
    }
    return null;
  }
}
