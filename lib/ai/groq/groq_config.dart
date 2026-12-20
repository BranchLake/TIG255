/// Groq settings. Groq is an alternative to Gemini for the online AI; see
/// `OnlineAi` for which one the app uses.
abstract final class GroqConfig {
  /// Set at build time: `--dart-define=GROQ_API_KEY=…` or
  /// `--dart-define-from-file=config/secrets.json`. Empty means Groq is
  /// not available.
  static const apiKey = String.fromEnvironment('GROQ_API_KEY');

  /// A production model with tool calling and JSON-schema output. No
  /// production Groq model takes images (only preview models do).
  static const model = 'openai/gpt-oss-120b';

  static final baseUri = Uri.parse('https://api.groq.com/openai/v1/');

  /// Per request. Grundlig reasons longer.
  static const snabbTimeout = Duration(seconds: 60);
  static const grundligTimeout = Duration(seconds: 180);
  static const connectTimeout = Duration(seconds: 15);

  /// The wait before the one retry after an HTTP 5xx.
  static const serviceRetryDelay = Duration(seconds: 2);

  /// The longest `retry-after` (HTTP 429) worth waiting for once.
  static const maxRetryDelay = Duration(seconds: 30);

  /// A 429 that says to wait this long or longer is a used-up quota, not a
  /// per-minute limit: far over [maxRetryDelay].
  static const quotaWaitThreshold = Duration(minutes: 5);
}
