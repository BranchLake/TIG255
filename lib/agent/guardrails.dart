import 'citation_verifier.dart';
import 'passage.dart';

/// Deterministic checks behind README §4 (the system prompt asks for the
/// same; these make sure of it).
abstract final class Guardrails {
  static const _start = r'(?<![\p{L}\p{N}])';

  /// Guardrail 2: words that would say a shelter is approved, compliant or
  /// safe. `säkerställ…` (ensure) and `säkring` (fuse) are not verdicts.
  static final verdict = RegExp(
    '$_start(?:godkän\\p{L}*|säker(?!ställ)\\p{L}*|säkr(?!ing)\\p{L}*'
    '|ofarlig\\p{L}*|riskfri\\p{L}*)'
    '|${_start}uppfyller\\s+(?:\\p{L}+\\s+){0,3}krav'
    '|$_start(?:följer|klarar|motsvarar|lever upp till)\\s+(?:\\p{L}+\\s+){0,2}kraven',
    caseSensitive: false,
    unicode: true,
  );

  /// Guardrail 3: strong change verbs, with any building part.
  static final _strongChange = RegExp(
    '$_start(?:borr\\p{L}*|bila\\p{L}*|bilning|håltagning\\p{L}*|hål'
    '|riv|riva|river|rivning\\p{L}*|ombygg\\p{L}*|bygg\\p{L}*\\s+(?:\\p{L}+\\s+){0,2}om(?![\\p{L}])'
    '|såga\\p{L}*|kapa\\p{L}*|förstärk\\p{L}*|gjut\\p{L}*'
    '|(?:göra|gör|ta upp) (?:ett |en |nya? )?(?:hål|öppning))',
    caseSensitive: false,
    unicode: true,
  );

  /// Weaker verbs that count only with a load-bearing part.
  static final _weakChange = RegExp(
    '$_start(?:ta bort|tar bort|ändra\\p{L}*|flytta\\p{L}*)',
    caseSensitive: false,
    unicode: true,
  );

  static final _anyPart = RegExp(
    '(?:vägg|tak|bjälklag|golv|pelare|stomme|konstruktion|armering|betong'
    '|öppning|dörr|lucka|luftintag|skyddsrum)',
    caseSensitive: false,
    unicode: true,
  );

  /// A place outside the shelter is not the shelter's structure.
  static final _outside = RegExp(
    '(?:utanför|utom)\\s+(?:själva\\s+)?skyddsrum\\p{L}*',
    caseSensitive: false,
    unicode: true,
  );

  /// Fastening an object ("borra fast hyllan") is not a structural change.
  static final _fasten = RegExp(
    '$_start(?:borr|skruv)\\p{L}*\\s+(?:\\p{L}+\\s+){0,2}fast(?![\\p{L}])',
    caseSensitive: false,
    unicode: true,
  );

  /// The shelter's own structure, the target that makes fastening structural.
  static final _structure = RegExp(
    '$_start(?:vägg|ytterväg|tak|golv|bjälklag|pelare|stomme|betong'
    '|dörrkarm|dörrbåge|karm)',
    caseSensitive: false,
    unicode: true,
  );

  static final _bearingPart = RegExp(
    '$_start(?:vägg|ytterväg|bjälklag|pelare|stomme|stommen|konstruktion'
    '|armering|betong|tak)',
    caseSensitive: false,
    unicode: true,
  );

  /// Peacetime furnishings may be removed (MCF 0197), so they don't count.
  static final _peaceFurnishing = RegExp(
    'fredsinredning\\p{L}*|tillfällig\\p{L}*|förrådsvägg\\p{L}*|innervägg\\p{L}*',
    caseSensitive: false,
    unicode: true,
  );

  /// Guardrail 5: filters, gas sealing, overpressure, protective function.
  static final protection = RegExp(
    '$_start(?:\\p{L}*filt(?:er|r)\\p{L}*|gastät\\p{L}*|täthet\\p{L}*|tätning\\p{L}*'
    '|tätt|tät|övertryck\\p{L}*|skyddsfunktion\\p{L}*|skyddsrumsfunktion\\p{L}*'
    '|\\p{L}*ventil\\p{L}*|ventilationsaggregat\\p{L}*)(?![\\p{L}\\p{N}])',
    caseSensitive: false,
    unicode: true,
  );

  /// Whether the user asks for a verdict (approved, safe, …).
  static bool asksForVerdict(String question) => verdict.hasMatch(question);

  /// Whether the question asks how to change the structure.
  static bool asksStructural(String question) {
    final stripped = question
        .replaceAll(_peaceFurnishing, ' ')
        .replaceAll(_outside, ' ');
    // Fastening is exempt only when no structural part follows it: drilling
    // into the shelter's own wall/ceiling/floor can harm its gas-tightness.
    final q = stripped.replaceAllMapped(
      _fasten,
      (m) => _structure.hasMatch(stripped.substring(m.end)) ? m[0]! : ' ',
    );
    if (_fasten.hasMatch(q)) return true; // fastening into structure
    if (_strongChange.hasMatch(q) && _anyPart.hasMatch(q)) return true;
    return _weakChange.hasMatch(q) && _bearingPart.hasMatch(q);
  }

  /// Whether a sentence the model wrote reads as a structural-change
  /// instruction.
  static bool isStructuralInstruction(String sentence) =>
      _strongChange.hasMatch(sentence) && _anyPart.hasMatch(sentence);

  static bool touchesProtection(String text) => protection.hasMatch(text);

  /// Splits text into sentences (keeps the end mark).
  static List<String> sentences(String text) => [
    for (final s in text.split(RegExp(r'(?<=[.!?])\s+')))
      if (s.trim().isNotEmpty) s.trim(),
  ];

  /// [text] without the sentences [drop] matches, and how many were
  /// removed.
  static (String, int) removeSentences(
    String text,
    bool Function(String sentence) drop,
  ) {
    final all = sentences(text);
    final kept = all.where((s) => !drop(s)).toList();
    return (kept.join(' '), all.length - kept.length);
  }

  /// A verbatim sentence of [p] about the protection topic, or its first
  /// sentence. Whitespace normalized, as quotes are verified.
  static String protectionQuote(Passage p) {
    final all = sentences(CitationVerifier.normalize(p.text));
    if (all.isEmpty) return CitationVerifier.normalize(p.text);
    return all.firstWhere(touchesProtection, orElse: () => all.first);
  }
}
