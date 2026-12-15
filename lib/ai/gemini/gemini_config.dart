/// Gemini settings (README §5, §11). One place to change the model.
abstract final class GeminiConfig {
  /// Set at build time: `--dart-define=GEMINI_API_KEY=…` or
  /// `--dart-define-from-file=config/secrets.json`. README §11 accepts a
  /// key built into the PoC. Empty means online AI is not available.
  static const apiKey = String.fromEnvironment('GEMINI_API_KEY');

  static const model = 'gemini-3.8-flash';

  /// Used when [model] is overloaded (HTTP 5xx) or does not answer in time.
  static const fallbackModel = 'gemini-3.5-flash';

  static final baseUri = Uri.parse(
    'https://generativelanguage.googleapis.com/v1beta/',
  );

  /// Per request. Grundlig thinks longer.
  static const snabbTimeout = Duration(seconds: 60);
  static const grundligTimeout = Duration(seconds: 180);
  static const connectTimeout = Duration(seconds: 15);

  /// The wait before the one retry after an HTTP 5xx.
  static const serviceRetryDelay = Duration(seconds: 2);

  /// After [model] fails, requests go straight to [fallbackModel] this long.
  static const fallbackCooldown = Duration(minutes: 5);
}
