import 'dart:convert';

import 'cut_text.dart';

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
      'description':
          'Svaret på svenska: först ett kärnsvar på en eller två '
          'meningar, sedan högst två korta stycken med detaljer.',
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
          'Bara när två hämtade avsnitt ger olika besked om samma sak.',
      'properties': {
        'firstChunkId': {'type': 'string'},
        'secondChunkId': {'type': 'string'},
        'description': {
          'type': 'string',
          'description':
              'Hur avsnitten skiljer sig, kort och neutralt, utan att välja.',
        },
      },
      'required': ['firstChunkId', 'secondChunkId', 'description'],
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
///
/// [onDevice]: the same fields without descriptions (the system prompt
/// explains them) and with `maxItems` / `maxLength` bounds, so a complete
/// answer always fits the on-device model's output limit (1 024 tokens).
/// Without the bounds a long answer was cut off mid-JSON and failed.
Map<String, Object?> answerSchema({
  bool ideaMode = false,
  bool onDevice = false,
}) {
  final base = ideaMode ? _withIdeas(answerJsonSchema) : answerJsonSchema;
  return onDevice ? _bounded(base, '') : base;
}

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
/// 2 150 characters in Idéläge: at 2,5 characters per token that is under
/// 85 % of the 1 024-token output limit. Few but long paragraphs, so a step
/// and its measures fit; [DraftAnswer.withoutCutTexts] ends the texts that
/// still reach their limit. Chunk ids are allowed 64 characters: the
/// longest in the library has 59.
const onDeviceSchemaBounds = <String, int>{
  '/paragraphs': 2,
  '/paragraphs/text': 410,
  '/paragraphs/citations': 2,
  '/paragraphs/citations/*': 64,
  '/quotes': 1,
  '/quotes/chunkId': 64,
  '/quotes/text': 160,
  '/conflict/firstChunkId': 64,
  '/conflict/secondChunkId': 64,
  '/conflict/description': 100,
  '/own_thoughts': 1,
  '/own_thoughts/*': 100,
  '/ideas': 2,
  '/ideas/*': 140,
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

  /// This draft with every text that reached its limit in [bounds] trimmed
  /// to whole sentences and marked with " …" ([CutText.finish]). An own
  /// thought or idea that was cut is dropped. Quotes are only
  /// marked: `finalize` completes them from the passage.
  DraftAnswer withoutCutTexts([Map<String, int> bounds = onDeviceSchemaBounds]) {
    List<String> whole(List<String> texts, String path) => [
      for (final t in texts)
        if (CutText.finish(t, bounds[path]!, keepStart: false)
            case final text? when text.isNotEmpty)
          text,
    ];
    DraftParagraph paragraph(DraftParagraph p) {
      final cap = bounds['/paragraphs/text']!;
      final text = CutText.finish(p.text, cap, keepStart: true)!;
      return DraftParagraph(
        text,
        p.citations,
        unfinished: CutText.isCut(p.text, cap),
      );
    }

    final c = conflict;
    final description = c?.description;
    return DraftAnswer(
      status: status,
      paragraphs: [for (final p in paragraphs) paragraph(p)],
      quotes: [
        for (final q in quotes)
          DraftQuote(
            q.chunkId,
            q.text,
            cut: CutText.isCut(q.text, bounds['/quotes/text']!),
          ),
      ],
      conflict: c == null || description == null
          ? c
          : DraftConflict(
              c.firstChunkId,
              c.secondChunkId,
              CutText.finish(
                description,
                bounds['/conflict/description']!,
                keepStart: true,
              ),
            ),
      ownThoughts: whole(ownThoughts, '/own_thoughts/*'),
      ideas: whole(ideas, '/ideas/*'),
    );
  }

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
          // Not trimmed: the length tells whether it was cut off.
          if (t is String && t.trim().isNotEmpty) t,
      ],
      ideas: [
        if (decoded['ideas'] is List)
          for (final t in decoded['ideas'] as List)
            if (t is String && t.trim().isNotEmpty) t,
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
  const DraftParagraph(this.text, this.citations, {this.unfinished = false});
  final String text;
  final List<String> citations;

  /// Cut off by the size limit, with no whole sentence to end at.
  final bool unfinished;
}

class DraftQuote {
  const DraftQuote(this.chunkId, this.text, {this.cut = false});
  final String chunkId;
  final String text;

  /// Cut off by the size limit.
  final bool cut;
}

class DraftConflict {
  const DraftConflict(this.firstChunkId, this.secondChunkId, this.description);
  final String firstChunkId;
  final String secondChunkId;
  final String? description;
}
