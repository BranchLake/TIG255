/// Gemini settings (README §5, §11). One place to change the model.
abstract final class GeminiConfig {
  /// Set at build time: `--dart-define=GEMINI_API_KEY=…` or
  /// `--dart-define-from-file=config/secrets.json`. README §11 accepts a
  /// key built into the PoC. Empty means online AI is not available.
  static const apiKey = String.fromEnvironment('GEMINI_API_KEY');

  static const model = 'gemini-3.8-flash';

  static final baseUri = Uri.parse(
    'https://generativelanguage.googleapis.com/v1beta/',
  );

  /// Per request. Grundlig thinks longer.
  static const snabbTimeout = Duration(seconds: 60);
  static const grundligTimeout = Duration(seconds: 180);
  static const connectTimeout = Duration(seconds: 15);
}
