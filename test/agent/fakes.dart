import 'dart:convert';

import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/agent/tools.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/library/library_models.dart';
import 'package:shelter/retrieval/retriever.dart';

const testVersion = '2026.12.0';

/// A [ChatEngine] that plays back scripted replies and records requests.
class ScriptedEngine implements ChatEngine {
  ScriptedEngine({
    List<ModelMessage>? toolReplies,
    this.onToolTurn,
    List<String>? jsonReplies,
    this.onJsonTurn,
  }) : _toolReplies = toolReplies ?? [],
       _jsonReplies = jsonReplies ?? [];

  final List<ModelMessage> _toolReplies;
  final ModelMessage Function(EngineConversation c, int turn)? onToolTurn;
  final List<String> _jsonReplies;
  final String Function(EngineConversation c)? onJsonTurn;

  final toolTurns = <EngineConversation>[];
  final toolSpecs = <List<ToolSpec>>[];
  final jsonTurns = <EngineConversation>[];
  final thinking = <ThinkingLevel>[];

  @override
  Future<EngineAvailability> availability() async =>
      const EngineAvailability.available();

  @override
  Future<ModelMessage> toolTurn(
    EngineConversation conversation, {
    required List<ToolSpec> tools,
    required ThinkingLevel thinking,
  }) async {
    final turn = toolTurns.length;
    toolTurns.add(conversation);
    toolSpecs.add(tools);
    this.thinking.add(thinking);
    final script = onToolTurn;
    if (script != null) return script(conversation, turn);
    return turn < _toolReplies.length
        ? _toolReplies[turn]
        : const ModelMessage(text: 'Klar.');
  }

  @override
  Future<String> jsonTurn(
    EngineConversation conversation, {
    required Map<String, Object?> schema,
    required ThinkingLevel thinking,
  }) async {
    final turn = jsonTurns.length;
    jsonTurns.add(conversation);
    final script = onJsonTurn;
    if (script != null) return script(conversation);
    return turn < _jsonReplies.length
        ? _jsonReplies[turn]
        : jsonEncode({'status': 'nothing_found', 'paragraphs': []});
  }
}

/// A model reply that searches once per query.
ModelMessage searches(List<String> queries) => ModelMessage(
  toolCalls: [
    for (final (i, q) in queries.indexed)
      ToolCall(id: 'c$i', name: 'search_library', args: {'query': q}),
  ],
);

String answerJson({
  String status = 'answered',
  List<(String, List<String>)> paragraphs = const [],
  List<(String, String)> quotes = const [],
  Map<String, Object?>? conflict,
}) => jsonEncode({
  'status': status,
  'paragraphs': [
    for (final (text, cites) in paragraphs) {'text': text, 'citations': cites},
  ],
  'quotes': [
    for (final (id, text) in quotes) {'chunkId': id, 'text': text},
  ],
  'conflict': ?conflict,
});

SearchHit hit(String chunkId, String text, {String? title}) {
  final sectionId = chunkId.split('#').first;
  return SearchHit(
    chunkId: chunkId,
    chunkSeq: chunkId.hashCode,
    sectionId: sectionId,
    sectionTitle: title ?? 'Avsnitt $sectionId',
    sourceId: sectionId.split(':').first,
    text: text,
    snippet: text,
    pageStart: 10,
    pageEnd: 10,
    score: 1,
    matchKind: MatchKind.allTerms,
    libraryVersion: testVersion,
  );
}

/// Returns [hits] for every query and counts the calls.
class FakeRetriever implements Retriever {
  FakeRetriever(this.hits);

  final List<SearchHit> hits;
  final queries = <String>[];

  @override
  Future<List<SearchHit>> retrieve(
    String query, {
    int limit = 10,
    Set<String>? sourceIds,
  }) async {
    queries.add(query);
    return hits.take(limit).toList();
  }
}

/// In-memory sections; each has one chunk per text.
class FakeSections implements SectionSource {
  FakeSections(this.texts);

  /// Section id → chunk texts.
  final Map<String, List<String>> texts;

  @override
  LibrarySection? section(String id) {
    final chunks = texts[id];
    if (chunks == null) return null;
    return LibrarySection(
      id: id,
      sourceId: id.split(':').first,
      title: 'Avsnitt $id',
      level: 2,
      ordinal: 1,
      pageStart: 10,
      pageEnd: 10,
      text: chunks.join('\n'),
      sourceTitle: 'Källa ${id.split(':').first}',
      libraryVersion: testVersion,
    );
  }

  @override
  List<LibraryChunk> chunksOf(String sectionId) => [
    for (final (i, t) in (texts[sectionId] ?? const <String>[]).indexed)
      LibraryChunk(
        seq: i,
        id: '$sectionId#${i + 1}',
        sectionId: sectionId,
        ordinal: i + 1,
        pageStart: 10,
        pageEnd: 10,
        text: t,
        libraryVersion: testVersion,
      ),
  ];

  @override
  String? sourceTitle(String sourceId) => 'Källa $sourceId';
}

/// Library texts used across the agent tests.
const vattenText = '• Fyll upp vattenkärlen.';
const tathetText =
    'För att övertryck ska uppnås i skyddsrummet är det viktigt att '
    'skyddsrummet blir tätt.\nKontrollera att alla genomföringar är '
    'täta.';
const grundText =
    'Grundutrustningen ska förvaras i skyddsrummet. Den omfattar bland '
    'annat toalettkärl och vattenkärl.';

final defaultHits = [
  hit('MCF0197:iordningstallande:vattenkarl#1', vattenText),
  hit('MCF0197:iordningstallande:tathet#1', tathetText),
  hit('SR15:7:41#1', grundText),
];

AgentAnalyzer analyzerWith(
  ScriptedEngine engine, {
  Retriever? retriever,
  SectionSource? sections,
}) => AgentAnalyzer(
  engine: engine,
  retriever: retriever ?? FakeRetriever(defaultHits),
  sections:
      sections ??
      FakeSections({
        'SR15:7:41': [grundText, 'Del två.'],
      }),
  libraryVersion: testVersion,
);
