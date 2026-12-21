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

/// The `photo_checks` statuses: the photo shows the point holds, shows the
/// opposite, or doesn't show it. Never a verdict on the shelter.
const photoCheckStatuses = ['ser_ut_sa', 'ser_inte_ut_sa', 'syns_inte'];

/// `photo_checks`: what the photo shows, point by point, against what the
/// step and the retrieved passages say should hold. Only with a photo.
const Map<String, Object?> photoChecksSchema = {
  'type': 'array',
  'description':
      'Bara med foto: en rad per sak som steget eller avsnitten säger ska '
      'gälla och som fotot kan visa.',
  'items': {
    'type': 'object',
    'properties': {
      'point': {
        'type': 'string',
        'description': 'Det som ska gälla, kort, enligt avsnitten.',
      },
      'citations': {
        'type': 'array',
        'description': 'chunkId för avsnittet som säger det.',
        'items': {'type': 'string'},
      },
      'observation': {
        'type': 'string',
        'description': 'Vad fotot faktiskt visar om det, konkret.',
      },
      'status': {'type': 'string', 'enum': photoCheckStatuses},
    },
    'required': ['point', 'citations', 'observation', 'status'],
  },
};

/// [answerJsonSchema], plus `ideas` in Idéläge (README §4) and
/// `photo_checks` when the question has [photos].
///
/// [onDevice]: the same fields without descriptions (the system prompt
/// explains them) and with `maxItems` / `maxLength` bounds, so a complete
/// answer always fits the on-device model's output limit (1 024 tokens).
/// Without the bounds a long answer was cut off mid-JSON and failed. With
/// [photos] the other parts get tighter bounds ([onDevicePhotoBounds]) to
/// make room for the photo checks.
Map<String, Object?> answerSchema({
  bool ideaMode = false,
  bool onDevice = false,
  bool photos = false,
}) {
  var base = answerJsonSchema;
  if (photos) {
    base = _withBeforeStatus(base, 'photo_checks', photoChecksSchema);
  }
  if (ideaMode) base = _withBeforeStatus(base, 'ideas', _ideasSchema);
  if (!onDevice) return base;
  final bounds = photos
      ? {...onDeviceSchemaBounds, ...onDevicePhotoBounds}
      : onDeviceSchemaBounds;
  return _bounded(base, '', bounds);
}

const Map<String, Object?> _ideasSchema = {
  'type': 'array',
  'description': 'Idéläge: praktiska idéer och nödlösningar.',
  'items': {'type': 'string'},
};

/// [schema] with [key] added just before `status`, which stays last.
Map<String, Object?> _withBeforeStatus(
  Map<String, Object?> schema,
  String key,
  Map<String, Object?> value,
) {
  final props = schema['properties'] as Map<String, Object?>;
  return {
    ...schema,
    'properties': {
      for (final e in props.entries)
        if (e.key != 'status') e.key: e.value,
      key: value,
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
  '/paragraphs': 3,
  '/paragraphs/text': 200,
  '/paragraphs/citations': 2,
  '/paragraphs/citations/*': 64,
  '/quotes': 1,
  '/quotes/chunkId': 64,
  '/quotes/text': 160,
  '/conflict/firstChunkId': 64,
  '/conflict/secondChunkId': 64,
  '/conflict/description': 100,
  '/own_thoughts': 2,
  '/own_thoughts/*': 100,
  '/ideas': 2,
  '/ideas/*': 100,
};

/// With a photo, [onDeviceSchemaBounds] changed by these: the photo checks
/// get room, the paragraphs (which the checks partly repeat), own thoughts
/// and ideas get less, so the worst case stays under 85 % of the cap.
const onDevicePhotoBounds = <String, int>{
  '/paragraphs': 1,
  '/paragraphs/text': 160,
  '/quotes/text': 120,
  '/own_thoughts': 1,
  '/ideas': 1,
  '/photo_checks': 3,
  '/photo_checks/point': 70,
  '/photo_checks/citations': 1,
  '/photo_checks/citations/*': 64,
  '/photo_checks/observation': 110,
};

Map<String, Object?> _bounded(
  Map<String, Object?> node,
  String path, [
  Map<String, int> bounds = onDeviceSchemaBounds,
]) {
  final type = node['type'];
  final bound = bounds[path];
  return {
    for (final e in node.entries)
      if (e.key != 'description')
        e.key: switch (e.key) {
          'properties' => {
            for (final p in (e.value as Map<String, Object?>).entries)
              p.key: _bounded(
                p.value as Map<String, Object?>,
                '$path/${p.key}',
                bounds,
              ),
          },
          'items' => _bounded(
            e.value as Map<String, Object?>,
            (e.value as Map)['type'] == 'object' ? path : '$path/*',
            bounds,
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
    this.quotes = const [],
    this.conflict,
    this.ownThoughts = const [],
    this.ideas = const [],
    this.photoChecks = const [],
  });

  final String status;

  /// Only with a photo (`photo_checks`): what it shows, point by point.
  final List<DraftPhotoCheck> photoChecks;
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
      photoChecks: [
        for (final c in maps(decoded['photo_checks']))
          if (c['point'] is String &&
              c['observation'] is String &&
              photoCheckStatuses.contains(c['status']))
            DraftPhotoCheck(
              point: (c['point'] as String).trim(),
              observation: (c['observation'] as String).trim(),
              status: c['status'] as String,
              citations: [
                if (c['citations'] is List)
                  ...(c['citations'] as List).whereType<String>(),
              ],
            ),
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

class DraftPhotoCheck {
  const DraftPhotoCheck({
    required this.point,
    required this.observation,
    required this.status,
    required this.citations,
  });
  final String point;
  final String observation;

  /// One of [photoCheckStatuses].
  final String status;
  final List<String> citations;
}

class DraftConflict {
  const DraftConflict(this.firstChunkId, this.secondChunkId, this.description);
  final String firstChunkId;
  final String secondChunkId;
  final String? description;
}
