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

  /// The passage the model's `source_text` mostly comes from: one of
  /// [cited], else any retrieved one. Unlike a quote it is never shown, so
  /// small copying slips (hyphens, line breaks, sentences joined from two
  /// passages) are fine: at least 70 % of its three-word runs must be in
  /// what was retrieved. An invented sentence has almost none.
  Passage? basis(String sourceText, List<Passage> cited) {
    final runs = _runs(sourceText);
    if (runs.isEmpty) return null;
    final found = <String>{};
    Passage? best;
    var most = 0;
    for (final p in {...cited, ...ledger.passages}) {
      final hits = runs.intersection(_runs(p.text));
      found.addAll(hits);
      if (hits.length > most) {
        most = hits.length;
        best = p;
      }
    }
    return found.length >= runs.length * 0.7 ? best : null;
  }

  static final _word = RegExp(r'[\p{L}\p{N}]+', unicode: true);

  static Set<String> _runs(String text) {
    final words = [
      for (final m in _word.allMatches(text.toLowerCase())) m[0]!,
    ];
    // A very short source, like "Fyll upp vattenkärlen", is one run.
    return {
      for (var i = 0; i + 3 <= words.length; i++)
        words.sublist(i, i + 3).join(' '),
    };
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
