import 'dart:typed_data';

import '../agent/tools.dart';
import '../ai/analyzer.dart';
import 'figure_index.dart';

/// `find_similar_images`: the library figures most like the user's photo
/// (or, without a photo, like a short description). For
/// `AgentAnalyzer(extraTools: [...])`. It only compares pictures: the
/// result says "liknar", never that something is approved.
class FindSimilarImagesTool extends AgentTool {
  FindSimilarImagesTool(this.index, {this.currentPhoto});

  final FigureIndex index;

  /// Fallback photo source, for callers outside an `ask`. Inside an `ask`
  /// the photo of that request (`ledger.photos`) is used.
  final Uint8List? Function()? currentPhoto;

  static const name = 'find_similar_images';
  static const maxResults = 5;

  @override
  final spec = const ToolSpec(
    name: name,
    description:
        'Jämför användarens foto med bibliotekets bilder och ger de mest '
        'liknande. Utan foto: beskriv motivet i `query`. Resultatet är en '
        'visuell jämförelse, inte ett godkännande.',
    parameters: {
      'type': 'object',
      'properties': {
        'query': {
          'type': 'string',
          'description': 'Kort beskrivning av motivet, om inget foto finns.',
        },
        'stepId': {
          'type': 'string',
          'description': 'Steget bilden hör till, om det är känt.',
        },
        'topK': {'type': 'integer', 'description': 'Antal bilder, 1 till 5.'},
      },
    },
  );

  @override
  bool get countsAsSearch => false;

  @override
  Future<Map<String, Object?>> run(
    Map<String, Object?> args,
    RetrievalLedger ledger,
  ) async {
    final topK = switch (args['topK']) {
      final int n => n.clamp(1, maxResults),
      _ => 3,
    };
    final stepId = args['stepId'] is String ? args['stepId'] as String : null;
    final query = args['query'];
    final photo = ledger.photos.isNotEmpty
        ? ledger.photos.first.bytes
        : currentPhoto?.call();
    if (photo == null && (query is! String || query.trim().isEmpty)) {
      return {'error': 'Inget foto och ingen beskrivning att jämföra.'};
    }
    try {
      if (!await index.isAvailable()) {
        return {'error': 'Bildjämförelse stöds inte på den här enheten.'};
      }
      final matches = photo != null
          ? await index.findSimilar(photo, stepId: stepId, topK: topK)
          : await index.findSimilarToText(
              (query as String).trim(), stepId: stepId, topK: topK);
      if (matches.isEmpty) return {'matches': <Object?>[]};
      return {
        'matches': [
          for (final m in matches)
            {
              'figureId': m.figureId,
              'label': m.label,
              'caption': m.caption,
              'sectionId': m.sectionId,
              'likhet': m.level.label,
              'score': double.parse(m.score.toStringAsFixed(3)),
            },
        ],
        'note': 'Visuell jämförelse, inte ett godkännande. Citera sectionId.',
      };
    } catch (e) {
      return {'error': 'Bildjämförelsen misslyckades.'};
    }
  }
}
