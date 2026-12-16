/// Cleans text before it goes into the diagnostic log.
///
/// The log must never hold keys or the user's own text. Callers should
/// only log technical facts; this is the safety net for what slips through,
/// such as an exception message that echoes a request.
abstract final class LogSanitizer {
  /// Replaces a secret.
  static const redacted = '[BORTTAGET]';

  /// Longest message kept; the rest is cut.
  static const maxMessageLength = 600;

  /// Longest quoted string kept; longer ones are likely free text.
  static const maxQuotedLength = 60;

  static final _patterns = <(RegExp, String Function(Match))>[
    // Google API keys.
    (RegExp(r'AIza[0-9A-Za-z_\-]{10,}'), (_) => redacted),
    // Groq API keys.
    (RegExp(r'\bgsk_[A-Za-z0-9]{8,}'), (_) => redacted),
    // OpenAI/Anthropic style keys.
    (RegExp(r'\bsk-[A-Za-z0-9_\-]{8,}'), (_) => redacted),
    // Authorization headers.
    (
      RegExp(r'\bBearer\s+[A-Za-z0-9._~+/=\-]+', caseSensitive: false),
      (_) => 'Bearer $redacted',
    ),
    // key=..., api_key=..., token=... in URLs and form bodies.
    (
      RegExp(
        r'([?&;](?:key|api[_-]?key|access[_-]?token|token|auth)=)[^&\s#"]+',
        caseSensitive: false,
      ),
      (m) => '${m[1]}$redacted',
    ),
    // "x-goog-api-key: ...", "api_key": "...", apiKey = ...
    (
      RegExp(
        r'''((?:x-goog-api-key|api[_-]?key|apikey|secret|password)["']?\s*[:=]\s*["']?)[^\s"',;}]+''',
        caseSensitive: false,
      ),
      (m) => '${m[1]}$redacted',
    ),
    // Long quoted strings: prompts, answers or document text in an error.
    (
      RegExp('"([^"\\n]{$maxQuotedLength,})"'),
      (m) => '"[text borttagen, ${m[1]!.length} tecken]"',
    ),
    (
      RegExp("'([^'\\n]{$maxQuotedLength,})'"),
      (m) => "'[text borttagen, ${m[1]!.length} tecken]'",
    ),
  ];

  /// Removes secrets and long free text, and cuts [text] to [maxLength].
  static String clean(String text, {int maxLength = maxMessageLength}) {
    var out = text;
    for (final (pattern, replace) in _patterns) {
      out = out.replaceAllMapped(pattern, replace);
    }
    if (out.length > maxLength) {
      final cut = out.length - maxLength;
      out = '${out.substring(0, maxLength)} … [förkortad, $cut tecken till]';
    }
    return out;
  }

  /// A stack trace: secrets removed, at most [maxLines] frames.
  static String stack(StackTrace stack, {int maxLines = 30}) {
    final lines = stack.toString().trimRight().split('\n');
    final kept = lines.take(maxLines).map((l) => clean(l, maxLength: 300));
    final more = lines.length - maxLines;
    return [...kept, if (more > 0) '… $more rader till'].join('\n');
  }
}
