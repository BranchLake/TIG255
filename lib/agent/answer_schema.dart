import 'dart:convert';

/// The answer JSON every engine must return in the structured phase
/// (README §8: one schema for both engines). Only JSON Schema keywords
/// that Gemini's `responseJsonSchema` and LiteRT-LM both support.
///
/// `status` comes last on purpose: models write properties in schema
/// order, and a model that picks the status first tends to commit to
/// `nothing_found` before it has read the passages through.
const Map<String, Object?> answerJsonSchema = {
  'type': 'object',
  'properties': {
    'paragraphs': {
      'type': 'array',
      'description': 'Svaret i korta stycken på svenska.',
      'items': {
        'type': 'object',
        'properties': {
          'text': {'type': 'string'},
          'citations': {
            'type': 'array',
            'description':
                'chunkId för de hämtade avsnitt som stycket bygger på.',
            'items': {'type': 'string'},
          },
        },
        'required': ['text', 'citations'],
      },
    },
    'quotes': {
      'type': 'array',
      'description': 'Ordagranna citat ur hämtade avsnitt.',
      'items': {
        'type': 'object',
        'properties': {
          'chunkId': {'type': 'string'},
          'text': {'type': 'string'},
        },
        'required': ['chunkId', 'text'],
      },
    },
    'conflict': {
      'type': 'object',
      'description':
          'Bara när två hämtade avsnitt säger olika eller är otydliga.',
      'properties': {
        'firstChunkId': {'type': 'string'},
        'secondChunkId': {'type': 'string'},
        'description': {'type': 'string'},
      },
      'required': ['firstChunkId', 'secondChunkId'],
    },
    'own_thoughts': {
      'type': 'array',
      'description': 'Egna tankar utan citations, inte från källorna.',
      'items': {'type': 'string'},
    },
    'status': {
      'type': 'string',
      'enum': ['answered', 'nothing_found', 'off_topic', 'refused_structural'],
      'description':
          'answered: minst ett stycke bygger på hämtade avsnitt. '
          'nothing_found: inget hämtat avsnitt hjälper. off_topic: frågan '
          'gäller inte skyddsrum. refused_structural: frågan gäller '
          'ändringar i konstruktionen.',
    },
  },
  'required': ['paragraphs', 'status'],
};

/// [answerJsonSchema], plus `ideas` in Idéläge (README §4).
Map<String, Object?> answerSchema({bool ideaMode = false}) {
  if (!ideaMode) return answerJsonSchema;
  final props = answerJsonSchema['properties'] as Map<String, Object?>;
  return {
    ...answerJsonSchema,
    'properties': {
      for (final e in props.entries)
        if (e.key != 'status') e.key: e.value,
      'ideas': {
        'type': 'array',
        'description': 'Idéläge: praktiska idéer och nödlösningar.',
        'items': {'type': 'string'},
      },
      'status': props['status'],
    },
  };
}

/// The model's unverified answer, parsed from [answerJsonSchema] JSON.
class DraftAnswer {
  const DraftAnswer({
    required this.status,
    this.paragraphs = const [],
    this.quotes = const [],
    this.conflict,
    this.ownThoughts = const [],
    this.ideas = const [],
  });

  final String status;
  final List<DraftParagraph> paragraphs;
  final List<DraftQuote> quotes;
  final DraftConflict? conflict;

  /// The model's own, uncited thoughts (`own_thoughts`).
  final List<String> ownThoughts;

  /// Idéläge only (`ideas`): improvised solutions and ideas.
  final List<String> ideas;

  /// Parses [json]. Throws [FormatException] if it isn't an object with a
  /// known status. Unknown or ill-typed optional parts are skipped.
  factory DraftAnswer.parse(String json) {
    final decoded = jsonDecode(_stripFence(json));
    if (decoded is! Map) throw const FormatException('Not a JSON object');
    final status = decoded['status'];
    if (status is! String || !_statuses.contains(status)) {
      throw FormatException('Unknown status: $status');
    }
    List<Map> maps(Object? v) => v is List ? v.whereType<Map>().toList() : [];
    final conflict = decoded['conflict'];
    return DraftAnswer(
      status: status,
      paragraphs: [
        for (final p in maps(decoded['paragraphs']))
          if (p['text'] is String)
            DraftParagraph(p['text'] as String, [
              if (p['citations'] is List)
                ...(p['citations'] as List).whereType<String>(),
            ]),
      ],
      quotes: [
        for (final q in maps(decoded['quotes']))
          if (q['text'] is String)
            DraftQuote(
              q['chunkId'] is String ? q['chunkId'] as String : '',
              q['text'] as String,
            ),
      ],
      conflict:
          conflict is Map &&
              conflict['firstChunkId'] is String &&
              conflict['secondChunkId'] is String
          ? DraftConflict(
              conflict['firstChunkId'] as String,
              conflict['secondChunkId'] as String,
              conflict['description'] is String
                  ? conflict['description'] as String
                  : null,
            )
          : null,
      ownThoughts: [
        for (final t in [
          if (decoded['own_thoughts'] is List) ...decoded['own_thoughts'],
          if (decoded['ownThoughts'] is List) ...decoded['ownThoughts'],
        ])
          if (t is String && t.trim().isNotEmpty) t.trim(),
      ],
      ideas: [
        if (decoded['ideas'] is List)
          for (final t in decoded['ideas'] as List)
            if (t is String && t.trim().isNotEmpty) t.trim(),
      ],
    );
  }

  static const _statuses = {
    'answered',
    'nothing_found',
    'off_topic',
    'refused_structural',
  };

  /// Tolerates a ```json fence around the object.
  static String _stripFence(String s) {
    final t = s.trim();
    if (!t.startsWith('```')) return t;
    final start = t.indexOf('\n');
    final end = t.lastIndexOf('```');
    return start < 0 || end <= start ? t : t.substring(start + 1, end);
  }
}

class DraftParagraph {
  const DraftParagraph(this.text, this.citations);
  final String text;
  final List<String> citations;
}

class DraftQuote {
  const DraftQuote(this.chunkId, this.text);
  final String chunkId;
  final String text;
}

class DraftConflict {
  const DraftConflict(this.firstChunkId, this.secondChunkId, this.description);
  final String firstChunkId;
  final String secondChunkId;
  final String? description;
}
