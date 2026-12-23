/// Texts the on-device model could not finish: its answer schema caps every
/// string (`onDeviceSchemaBounds`), so a long one stops mid-word. This finds
/// them and ends them at a whole sentence.
abstract final class CutText {
  /// Abbreviations whose full stop never ends a sentence.
  static const _abbreviations = {
    't.ex', 'bl.a', 'dvs', 'd.v.s', 'sid', 'ca', 'nr', 'kap', 'fig', //
    'tab', 'jfr', 'enl', 'resp', 'inkl', 'exkl', 'max', 'min', 'kl', 'st', //
    'avsn', 'f.d', 's.k', 'p.g.a', 'pga', 't.o.m', 'fr.o.m', 'ev', 'obs', //
    'tex', 'mom', 'temp', 'tel', 'ggr', 'mm', 'cm', 'm.fl', 'alt', 'ung', //
  };

  static final _endMark = RegExp(r'[.!?…]+[)\]”"»’]*(?=\s|$)');
  static final _newBlock = RegExp(r'\n(?=\s*(?:\n|[-•*–]\s|\d{1,2}[.)]\s))');
  static final _startsSentence = RegExp(
    r'^\s*[(\[”"“«*_–•-]*\s*[\p{Lu}\p{N}]',
    unicode: true,
  );
  /// "2,5 m. Bredden …": a unit after a number, then a new sentence.
  static final _unitEnd = RegExp(r'\d\s*(?:m|l|h|g|cm|mm|st|ggr)\.$');
  static final _capital = RegExp(r'^\s*\p{Lu}', unicode: true);
  static final _digitEnd = RegExp(r'\d\.$');
  static final _listNumber = RegExp(r'(?:^|\n)\s*\d{1,2}\.$');

  /// Words that make the unfinished rest a warning or a restriction: then as
  /// much of it as possible is shown.
  static final _restricts = RegExp(
    r'(?<![\p{L}])(?:men|dock|däremot|utom|undantag\p{L}*|förutsatt|såvida'
    r'|endast|bara|aldrig|inte|ej|undvik\p{L}*|varning\p{L}*|obs|fara'
    r'|farlig\p{L}*|förbjud\p{L}*)(?![\p{L}])'
    r'|^\s*(?:om|innan|först|risk\p{L}*)(?![\p{L}])',
    caseSensitive: false,
    unicode: true,
  );

  /// Whether [text], as the model wrote it, reached [cap] characters
  /// without ending its sentence. A shorter text is always complete, with
  /// or without a full stop.
  static bool isCut(String text, int cap) =>
      text.runes.length >= cap && !_ends(text.trimRight());

  /// Ends every text that was trimmed, so the reader sees that something is
  /// missing: the part that went may have been a warning.
  static const mark = ' …';

  /// [text] if it is complete. A cut text ends at its last whole sentence,
  /// followed by [mark]. Without one, or when the unfinished part reads as a
  /// warning or a restriction, it ends at a word instead.
  ///
  /// Without [keepStart] a cut text is null.
  static String? finish(String text, int cap, {required bool keepStart}) {
    if (!isCut(text, cap)) return text;
    if (!keepStart) return null;
    final ends = boundaries(text);
    return ends.isEmpty || _restricts.hasMatch(text.substring(ends.last))
        ? atWordEnd(text)
        : '${text.substring(0, ends.last).trim()}$mark';
  }

  /// [text] without its last, maybe unfinished, word or number, and [mark].
  static String atWordEnd(String text) {
    var t = text.trimRight();
    if (t.length == text.length) {
      final space = t.lastIndexOf(RegExp(r'\s'));
      if (space > 0) t = t.substring(0, space);
    }
    return '${t.replaceFirst(RegExp(r'[\s,;:–(-]+$'), '')}$mark';
  }

  /// Offsets in [text] just after each whole sentence or list item that has
  /// something after it.
  static List<int> boundaries(String text) {
    final ends = <int>{};
    for (final m in _endMark.allMatches(text)) {
      if (m.end >= text.length) continue;
      final before = text.substring(0, m.end);
      if (!_startsSentence.hasMatch(text.substring(m.end))) continue;
      final unit =
          _unitEnd.hasMatch(before) && _capital.hasMatch(text.substring(m.end));
      if (!unit && _isAbbreviation(before) || _listNumber.hasMatch(before)) continue;
      ends.add(m.end);
    }
    for (final m in _newBlock.allMatches(text)) {
      final line = text.substring(0, m.start).split('\n').last.trim();
      if (line.isNotEmpty && !line.endsWith(':')) ends.add(m.start);
    }
    return ends.toList()..sort();
  }

  /// [text] in sentences and list items, each with the space after it, so
  /// joining them gives [text] back. Knows abbreviations ("t.ex.").
  static List<String> split(String text) {
    final cuts = [0, ...boundaries(text), text.length];
    return [
      for (var i = 0; i + 1 < cuts.length; i++)
        if (cuts[i + 1] > cuts[i]) text.substring(cuts[i], cuts[i + 1]),
    ];
  }

  static bool _isAbbreviation(String before) {
    final word = RegExp(r'([^\s(\[”"“«]+)\.$').firstMatch(before)?[1];
    if (word == null) return false;
    return word.length == 1 && !RegExp(r'\d').hasMatch(word) ||
        _abbreviations.contains(word.toLowerCase());
  }

  // At the cap a digit and a full stop can be half a number ("2." of
  // "2.5"), so it does not count as an end.
  static bool _ends(String t) =>
      RegExp(r'[.!?…][)\]”"»’*]*$').hasMatch(t) &&
      !_isAbbreviation(t) &&
      !_digitEnd.hasMatch(t);
}
