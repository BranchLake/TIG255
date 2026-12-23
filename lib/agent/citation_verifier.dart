import 'agent_answer.dart';
import 'answer_schema.dart';
import 'cut_text.dart';
import 'tools.dart';

/// Checks the model's citations and quotes against what was actually
/// retrieved in this session (README §3, citation rule).
class CitationVerifier {
  CitationVerifier(this.ledger);

  final RetrievalLedger ledger;

  /// The retrieved passages [citations] name, without duplicates. Ids that
  /// weren't retrieved, or don't exist, are left out.
  List<Passage> verify(List<String> citations) {
    final seen = <String>{};
    return [
      for (final c in citations)
        for (final p in ledger.resolve(c))
          if (seen.add(p.chunkId)) p,
    ];
  }

  /// The single retrieved passage [chunkId] names, or null.
  Passage? single(String chunkId) {
    final hits = ledger.resolve(chunkId);
    return hits.isEmpty ? null : hits.first;
  }

  /// [quote] if it is a verbatim substring of a retrieved passage (the one
  /// it names, else any), ignoring only whitespace differences. Null
  /// otherwise, or if it is too short to mean anything.
  AnswerQuote? verifyQuote(DraftQuote quote) {
    final text = cleanQuote(quote.text);
    if (text.replaceAll(' ', '').length < minQuoteLength) return null;
    final candidates = [...ledger.resolve(quote.chunkId), ...ledger.passages];
    for (final p in candidates) {
      final source = normalize(p.text);
      final at = source.indexOf(text);
      if (at < 0) continue;
      return AnswerQuote(
        quote.cut ? _completed(source, at, at + text.length) : text,
        p,
      );
    }
    return null;
  }

  /// How far a quote cut off by the size limit is continued.
  static const _maxContinuation = 300;

  /// The quote [from]..[to] of [source], cut off by the size limit, with the
  /// rest of its sentence. A sentence too long for that ends at a word.
  static String _completed(String source, int from, int to) {
    final ends = [...CutText.boundaries(source), source.length];
    final end = ends.firstWhere((e) => e >= to);
    if (end - to <= _maxContinuation) return source.substring(from, end).trim();
    final before = ends.where((e) => e > from && e < to);
    return before.isEmpty
        ? CutText.atWordEnd(source.substring(from, to))
        : source.substring(from, before.last).trim();
  }

  static const minQuoteLength = 10;

  /// Whitespace collapsed to single spaces, trimmed.
  static String normalize(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

  /// The quote without surrounding quote marks or ellipses, normalized.
  static String cleanQuote(String s) => normalize(s)
      .replaceAll(
        RegExp(r'^(?:[\s"”“„«»…]|\.\.\.)+|(?:[\s"”“„«»…]|\.\.\.)+$'),
        '',
      )
      .trim();
}
