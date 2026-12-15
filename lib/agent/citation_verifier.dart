import 'agent_answer.dart';
import 'answer_schema.dart';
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
      if (normalize(p.text).contains(text)) return AnswerQuote(text, p);
    }
    return null;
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
