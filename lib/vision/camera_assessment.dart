import 'dart:typed_data';

import '../ai/analyzer.dart';
import '../language.dart';
import 'figure_index.dart';

/// The AI assessment of a Kamerakoll photo. It only builds the request and
/// asks the analyzer; the answer goes through the same citation checks and
/// guardrails as Fråga. It never ticks a step: it has no access to progress.
abstract final class CameraAssessment {
  static String get button => tr('Bedöm med AI', 'Assess with AI');
  static String get loading => tr(
    'AI bedömer fotot mot källorna …',
    'The AI is assessing the photo against the sources …',
  );
  static String get failed => tr(
    'Bedömningen misslyckades. Försök igen.',
    'The assessment failed. Try again.',
  );
  static String get note => tr(
    'Bedömningen är AI-genererad och gäller bara fotot. Den bockar aldrig '
        'av något steg. Det gör du själv.',
    'The assessment is AI-generated and applies only to the photo. It never '
        'ticks off a step. You do that yourself.',
  );
  static String get onlineNote => tr(
    'Med online-AI skickas fotot och texten till Gemini. Med AI på '
        'telefonen stannar allt på telefonen.',
    'With online AI the photo and the text are sent to Gemini. With AI on '
        'the phone everything stays on the phone.',
  );

  /// The request: the photo, the best library figures with their sections,
  /// and a question the model answers from the sources. The match list is
  /// data given to the model, in `extractedText` (guardrail 4).
  /// [stepSourceIds] are the step's own library sections (its fixed
  /// references); they come first, before the sections of the similar
  /// figures.
  static AskRequest request({
    required Uint8List photo,
    required List<FigureMatch> matches,
    String? stepTitle,
    List<String> stepSourceIds = const [],
    ThinkingLevel thinking = ThinkingLevel.snabb,
    AnalyzerMode mode = AnalyzerMode.online,
  }) {
    final b = StringBuffer('Bibliotekets bilder som liknar fotot:\n');
    for (final m in matches) {
      b.writeln('- ${m.label}'
          '${(m.caption ?? '').trim().isEmpty ? '' : ' (${m.caption!.trim()})'}'
          ', avsnitt ${m.sectionId}, ${m.level.svLabel}');
    }
    final step = stepTitle == null ? 'steget' : 'steget "$stepTitle"';
    // The step's own sections first, then those of the similar figures.
    final sections = {
      ...stepSourceIds.take(3),
      ...matches.map((m) => m.sectionId),
    }.take(4).join(', ');
    return AskRequest(
      question:
          'Titta på användarens foto för $step. Hämta avsnitten ($sections) '
          'med get_section. Gå sedan igenom det som steget och avsnitten '
          'säger ska gälla och som ett foto kan visa, och beskriv för varje '
          'sak vad fotot faktiskt visar: till exempel om en dörröppning är '
          'fri eller om något står i vägen. Jämför också med bibliotekets '
          'bilder. Citera källorna. Säg aldrig att något är godkänt eller '
          'säkert.',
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
    List<String> stepSourceIds = const [],
  }) =>
      analyzer.ask(request(
        photo: photo,
        matches: matches,
        stepTitle: stepTitle,
        stepSourceIds: stepSourceIds,
      ));
}
