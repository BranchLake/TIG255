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
          'source_text': {
            'type': 'string',
            'description': 'Orden i avsnittet som texten bygger på, ordagrant.',
          },
          'text': {'type': 'string'},
          'citations': {
            'type': 'array',
            'description':
                'chunkId för de hämtade avsnitt som stycket bygger på.',
            'items': {'type': 'string'},
          },
        },
        'required': ['source_text', 'text', 'citations'],
      },
    },
    'steps': {
      'type': 'array',
      'description': 'Gör så här: en sak att göra per steg, i ordning.',
      'items': {
        'type': 'object',
        'properties': {
          'source_text': {
            'type': 'string',
            'description': 'Orden i avsnittet som texten bygger på, ordagrant.',
          },
          'text': {'type': 'string'},
          'citations': {
            'type': 'array',
            'description': 'chunkId för de hämtade avsnitt som steget bygger på.',
            'items': {'type': 'string'},
          },
        },
        'required': ['source_text', 'text', 'citations'],
      },
    },
    'follow_up': {
      'type': 'string',
      'description': 'En kort motfråga till användaren, eller tom.',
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
      'enum': [
        'answered',
        'needs_info',
        'nothing_found',
        'off_topic',
        'refused_structural',
      ],
      'description':
          'answered: minst ett stycke eller steg bygger på hämtade avsnitt. '
          'needs_info: motfrågan måste besvaras först. '
          'nothing_found: inget hämtat avsnitt hjälper. off_topic: frågan '
          'gäller inte skyddsrum. refused_structural: frågan gäller '
          'ändringar i konstruktionen.',
    },
  },
  'required': ['paragraphs', 'status'],
};

/// [answerJsonSchema], plus `ideas` in Idéläge (README §4).
///
/// [onDevice]: the same fields without descriptions (the system prompt
/// explains them) and with `maxItems` / `maxLength` bounds, so a complete
/// answer always fits the on-device model's output limit (1 024 tokens).
/// Without the bounds a long answer was cut off mid-JSON and failed. It has
/// no `quotes` (the app adds the verbatim quote itself, guardrail 5) and no
/// `own_thoughts` (the small model filled it with copied source text).
Map<String, Object?> answerSchema({
  bool ideaMode = false,
  bool onDevice = false,
  bool mayAsk = true,
}) {
  var base = ideaMode ? _withIdeas(answerJsonSchema) : answerJsonSchema;
  if (!mayAsk) base = _withoutAsking(base);
  return onDevice ? _bounded(_without(base, _onlineOnly), '') : base;
}

Map<String, Object?> _withoutAsking(Map<String, Object?> schema) {
  final rest = _without(schema, const {'follow_up'});
  final props = rest['properties'] as Map<String, Object?>;
  final status = props['status'] as Map<String, Object?>;
  return {
    ...rest,
    'properties': {
      ...props,
      'status': {
        'type': 'string',
        'enum': [
          for (final s in status['enum'] as List)
            if (s != 'needs_info') s,
        ],
      },
    },
  };
}

const _onlineOnly = {'quotes', 'own_thoughts'};

Map<String, Object?> _without(Map<String, Object?> schema, Set<String> keys) =>
    {
      ...schema,
      'properties': {
        for (final e in (schema['properties'] as Map<String, Object?>).entries)
          if (!keys.contains(e.key)) e.key: e.value,
      },
    };

Map<String, Object?> _withIdeas(Map<String, Object?> schema) {
  final props = schema['properties'] as Map<String, Object?>;
  return {
    ...schema,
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

/// Bounds per JSON path in the on-device schema. The worst case (every
/// array full, every string at its limit, plus JSON syntax) is about
/// 2 150 characters: at 2,5 characters per token that is under 85 % of the
/// 1 024-token output limit. Chunk ids are allowed 64 characters: the
/// longest in the library has 59.
const onDeviceSchemaBounds = <String, int>{
  '/paragraphs': 1,
  '/paragraphs/source_text': 80,
  '/paragraphs/text': 240,
  '/paragraphs/citations': 1,
  '/paragraphs/citations/*': 64,
  '/steps': 4,
  '/steps/source_text': 60,
  '/steps/text': 90,
  '/steps/citations': 1,
  '/steps/citations/*': 64,
  '/follow_up': 110,
  '/conflict/firstChunkId': 64,
  '/conflict/secondChunkId': 64,
  '/conflict/description': 90,
  '/ideas': 2,
  '/ideas/*': 100,
};

Map<String, Object?> _bounded(Map<String, Object?> node, String path) {
  final type = node['type'];
  final bound = onDeviceSchemaBounds[path];
  return {
    for (final e in node.entries)
      if (e.key != 'description')
        e.key: switch (e.key) {
          'properties' => {
            for (final p in (e.value as Map<String, Object?>).entries)
              p.key: _bounded(
                p.value as Map<String, Object?>,
                '$path/${p.key}',
              ),
          },
          'items' => _bounded(
            e.value as Map<String, Object?>,
            (e.value as Map)['type'] == 'object' ? path : '$path/*',
          ),
          _ => e.value,
        },
    if (type == 'array' && bound != null) 'maxItems': bound,
    if (type == 'string' && bound != null && !node.containsKey('enum'))
      'maxLength': bound,
  };
}

/// The model's unverified answer, parsed from [answerJsonSchema] JSON.
class DraftAnswer {
  const DraftAnswer({
    required this.status,
    this.paragraphs = const [],
    this.steps = const [],
    this.followUp = '',
    this.quotes = const [],
    this.conflict,
    this.ownThoughts = const [],
    this.ideas = const [],
  });

  final String status;
  final List<DraftParagraph> paragraphs;

  /// What to do, one action each, in order (`steps`).
  final List<DraftParagraph> steps;

  /// A question back to the user (`follow_up`), or empty.
  final String followUp;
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
    List<DraftParagraph> claims(Object? v) => [
      for (final p in maps(v))
        if (p['text'] is String)
          DraftParagraph(p['text'] as String, [
            if (p['citations'] is List)
              ...(p['citations'] as List).whereType<String>(),
          ], sourceText: p['source_text'] as Object?),
    ];
    final conflict = decoded['conflict'];
    final followUp = decoded['follow_up'];
    return DraftAnswer(
      status: status,
      paragraphs: claims(decoded['paragraphs']),
      steps: claims(decoded['steps']),
      followUp: followUp is String ? followUp.trim() : '',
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

  /// The draft with texts that [onDeviceSchemaBounds] cut off mid-sentence
  /// ended cleanly: at the last whole sentence, or else at a word with " …".
  /// A question or an idea without a whole sentence is dropped.
  DraftAnswer withCleanCuts() {
    String clean(String text, String path, {bool keepPart = true}) {
      final t = text.trim();
      // The limit may count bytes or tokens a little differently.
      if (t.length < onDeviceSchemaBounds[path]! * 0.9 ||
          RegExp(r'[.!?:)”"]$').hasMatch(t)) {
        return t;
      }
      final end = t.lastIndexOf(RegExp(r'[.!?](?=\s)'));
      if (end > 0) return t.substring(0, end + 1);
      if (!keepPart) return '';
      final space = t.lastIndexOf(' ');
      return '${space > 0 ? t.substring(0, space) : t} …';
    }

    return DraftAnswer(
      status: status,
      paragraphs: [
        for (final p in paragraphs)
          p.withText(clean(p.text, '/paragraphs/text')),
      ],
      steps: [
        for (final s in steps)
          s.withText(clean(s.text, '/steps/text')),
      ],
      followUp: clean(followUp, '/follow_up', keepPart: false),
      quotes: quotes,
      conflict: conflict,
      ownThoughts: ownThoughts,
      ideas: [
        for (final i in ideas)
          if (clean(i, '/ideas/*', keepPart: false) case final t
              when t.isNotEmpty)
            t,
      ],
    );
  }

  static const _statuses = {
    'answered',
    'needs_info',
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
  const DraftParagraph(this.text, this.citations, {Object? sourceText})
    : sourceText = sourceText is String ? sourceText : null;
  final String text;
  final List<String> citations;

  /// The words in the source this builds on, as the model copied them
  /// (`source_text`). Checked by the app, never shown. Null: not given.
  final String? sourceText;

  DraftParagraph withText(String text) =>
      DraftParagraph(text, citations, sourceText: sourceText);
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
