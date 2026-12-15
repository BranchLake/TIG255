import 'dart:typed_data';

import '../ai/analyzer.dart';
import 'figure_index.dart';

/// The AI assessment of a Kamerakoll photo. It only builds the request and
/// asks the analyzer; the answer goes through the same citation checks and
/// guardrails as Fråga. It never ticks a step: it has no access to progress.
abstract final class CameraAssessment {
  static const button = 'Bedöm med AI';
  static const loading = 'AI bedömer fotot mot källorna …';
  static const failed = 'Bedömningen misslyckades. Försök igen.';
  static const note =
      'Bedömningen är AI-genererad och gäller bara fotot. Den bockar aldrig '
      'av något steg. Det gör du själv.';
  static const onlineNote =
      'Med online-AI skickas fotot och texten till Gemini. Med AI på '
      'telefonen stannar allt på telefonen.';

  /// The request: the photo, the best library figures with their sections,
  /// and a question the model answers from the sources. The match list is
  /// data given to the model, in `extractedText` (guardrail 4).
  static AskRequest request({
    required Uint8List photo,
    required List<FigureMatch> matches,
    String? stepTitle,
    ThinkingLevel thinking = ThinkingLevel.snabb,
    AnalyzerMode mode = AnalyzerMode.online,
  }) {
    final b = StringBuffer('Bibliotekets bilder som liknar fotot:\n');
    for (final m in matches) {
      b.writeln('- ${m.label}'
          '${(m.caption ?? '').trim().isEmpty ? '' : ' (${m.caption!.trim()})'}'
          ', avsnitt ${m.sectionId}, ${m.level.label}');
    }
    final step = stepTitle == null ? 'steget' : 'steget "$stepTitle"';
    return AskRequest(
      question:
          'Bedöm användarens foto mot källorna för $step. Hämta avsnitten '
          '(${matches.map((m) => m.sectionId).toSet().join(', ')}) med '
          'get_section, jämför fotot med bibliotekets bilder och förklara '
          'vad källorna kräver och vad i fotot som liknar eller skiljer sig. '
          'Citera källorna. Säg aldrig att något är godkänt.',
      thinkingLevel: thinking,
      mode: mode,
      photos: [
        AskPhoto(
          bytes: photo,
          mimeType: 'image/png',
          extractedText: b.toString().trim(),
        ),
      ],
    );
  }

  static Future<AgentAnswer> assess(
    Analyzer analyzer, {
    required Uint8List photo,
    required List<FigureMatch> matches,
    String? stepTitle,
  }) =>
      analyzer.ask(request(
          photo: photo, matches: matches, stepTitle: stepTitle));
}
