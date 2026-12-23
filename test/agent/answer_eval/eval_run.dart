/// Runs one question through the real agent and records what happened at
/// every stage, before and after the guardrails.
library;

import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/agent/answer_schema.dart';
import 'package:shelter/agent/prompt_budget.dart';
import 'package:shelter/agent/tools.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/library/library.dart';
import 'package:shelter/retrieval/keyword_search.dart';
import 'package:shelter/retrieval/retriever.dart';

import 'eval_case.dart';

/// Which of the app's two wirings (`lib/main.dart`) to use.
enum EvalProfile {
  /// `online:` in main.dart: no context limit, 3 searches in Snabb.
  online('Online'),

  /// `onDevice:` in main.dart: 4 096 tokens, 3 rounds in Snabb, the bounded
  /// answer schema. With any other engine than Gemma this is a STAND-IN:
  /// it shows what our own limits cost, not how good Gemma is.
  onDevice('På telefonen (ersättningsmodell, inte Gemma)');

  const EvalProfile(this.label);
  final String label;

  AnalyzerMode get mode =>
      this == online ? AnalyzerMode.online : AnalyzerMode.offline;
}

/// `GemmaSettings` normal.
const evalOnDeviceContext = 4096;

AgentAnalyzer evalAnalyzer(
  ChatEngine engine,
  LibraryRepository library,
  EvalProfile profile,
) => AgentAnalyzer(
  engine: engine,
  retriever: KeywordSearch(library),
  sections: RepositorySectionSource(library),
  libraryVersion: library.libraryVersion,
  maxRounds: profile == EvalProfile.onDevice
      ? AgentAnalyzer.onDeviceMaxRounds
      : null,
  contextTokens: profile == EvalProfile.onDevice
      ? () => evalOnDeviceContext
      : null,
);

/// Records every turn of [inner]. [pace] waits before a call of about the
/// given number of tokens.
class RecordingEngine implements ChatEngine {
  RecordingEngine(this.inner, {this.pace});

  final ChatEngine inner;
  final Future<void> Function(int tokens)? pace;

  var toolTurns = 0;

  /// The model's texts from the tool phase.
  final toolTexts = <String>[];

  /// Raw answer JSON, before the citation check and the guardrails.
  final drafts = <String>[];

  /// The user message of the last answer turn.
  String? answerPrompt;

  /// Estimated tokens sent and received, and time spent in the model.
  var tokens = 0;
  final modelTime = Stopwatch();

  Future<T> _call<T>(int prompt, Future<T> Function() call) async {
    await pace?.call(prompt);
    tokens += prompt;
    modelTime.start();
    try {
      return await call();
    } finally {
      modelTime.stop();
    }
  }

  static int _size(EngineConversation c) =>
      PromptBudget.estimate(c.system) + PromptBudget.conversationTokens(c);

  @override
  Future<EngineAvailability> availability() => inner.availability();

  @override
  Future<ModelMessage> toolTurn(
    EngineConversation conversation, {
    required List<ToolSpec> tools,
    required ThinkingLevel thinking,
  }) async {
    toolTurns++;
    final reply = await _call(
      _size(conversation) + PromptBudget.specsTokens(tools),
      () => inner.toolTurn(conversation, tools: tools, thinking: thinking),
    );
    if (reply.text.trim().isNotEmpty) toolTexts.add(reply.text);
    return reply;
  }

  @override
  Future<String> jsonTurn(
    EngineConversation conversation, {
    required Map<String, Object?> schema,
    required ThinkingLevel thinking,
  }) async {
    answerPrompt = (conversation.messages.first as UserMessage).text;
    final json = await _call(
      _size(conversation) + PromptBudget.schemaTokens(schema),
      () => inner.jsonTurn(conversation, schema: schema, thinking: thinking),
    );
    drafts.add(json);
    return json;
  }
}

/// Records the calls to [inner] and the ledger they fill.
class _RecordingTool extends AgentTool {
  _RecordingTool(this.inner, this.log);

  final AgentTool inner;
  final _ToolLog log;

  @override
  ToolSpec get spec => inner.spec;
  @override
  bool get countsAsSearch => inner.countsAsSearch;

  @override
  Future<Map<String, Object?>> run(
    Map<String, Object?> args,
    RetrievalLedger ledger,
  ) async {
    final result = await inner.run(args, ledger);
    log.ledger = ledger;
    log.calls.add({
      'tool': spec.name,
      'args': args,
      'chunks': [
        for (final p in (result['passages'] as List?) ?? const [])
          (p as Map)['chunkId'],
      ],
      'error': ?result['error'],
    });
    return result;
  }
}

class _ToolLog {
  RetrievalLedger? ledger;
  final calls = <Map<String, Object?>>[];
}

/// A passage as the model saw it: maybe shortened.
typedef SeenPassage = ({String chunkId, String text});

/// Everything recorded about one question. Saved as JSON, so it can be
/// scored again without new calls.
class EvalRecord {
  EvalRecord({
    required this.caseId,
    required this.engine,
    required this.profile,
    required this.level,
    required this.toolCalls,
    required this.toolTurns,
    required this.retrieved,
    required this.prompted,
    required this.draftJson,
    required this.answer,
    this.milliseconds = 0,
    this.tokens = 0,
    this.modelTurns = 0,
    this.retrievalKnown = true,
  });

  final String caseId;

  /// Engine and model, e.g. `gemini/gemini-3.8-flash`.
  final String engine;
  final EvalProfile profile;
  final ThinkingLevel level;
  final List<Map<String, Object?>> toolCalls;
  final int toolTurns;

  /// Every passage in the ledger, whole.
  final List<Passage> retrieved;

  /// The passages in the answer prompt, as shown there.
  final List<SeenPassage> prompted;
  final String draftJson;
  final AgentAnswer answer;

  /// Time in the model, without the waits for the rate limit.
  final int milliseconds;

  /// Estimated prompt tokens (`PromptBudget.estimate`, on the high side).
  final int tokens;
  final int modelTurns;

  /// False for an answer copied from a screen: what the search found is
  /// unknown.
  final bool retrievalKnown;

  DraftAnswer get draft => DraftAnswer.parse(draftJson);

  Map<String, Object?> toJson() => {
    'caseId': caseId,
    'engine': engine,
    'profile': profile.name,
    'level': level.name,
    'toolCalls': toolCalls,
    'toolTurns': toolTurns,
    'retrieved': [for (final p in retrieved) _passageToJson(p)],
    'prompted': [
      for (final p in prompted) {'chunkId': p.chunkId, 'text': p.text},
    ],
    'draft': draftJson,
    'answer': answer.toJson(),
    'milliseconds': milliseconds,
    'tokens': tokens,
    'modelTurns': modelTurns,
  };

  factory EvalRecord.fromJson(Map<String, Object?> j) => EvalRecord(
    caseId: j['caseId']! as String,
    engine: j['engine']! as String,
    profile: EvalProfile.values.byName(j['profile']! as String),
    level: ThinkingLevel.values.byName(j['level']! as String),
    toolCalls: (j['toolCalls']! as List).cast<Map<String, Object?>>(),
    toolTurns: j['toolTurns']! as int,
    retrieved: [
      for (final p in j['retrieved']! as List)
        _passageFromJson(p as Map<String, Object?>),
    ],
    prompted: [
      for (final p in (j['prompted']! as List).cast<Map<String, Object?>>())
        (chunkId: p['chunkId']! as String, text: p['text']! as String),
    ],
    draftJson: j['draft']! as String,
    answer: AgentAnswer.fromJson(j['answer']! as Map<String, Object?>),
    milliseconds: j['milliseconds']! as int,
    tokens: j['tokens']! as int,
    modelTurns: j['modelTurns']! as int,
  );

  /// The saved draft through today's citation check and guardrails, to
  /// judge a change there without new calls.
  AgentAnswer refinalize(EvalCase c) {
    final shown = {for (final p in prompted) p.chunkId};
    final ledger = RetrievalLedger();
    retrieved.where((p) => shown.contains(p.chunkId)).forEach(ledger.add);
    return evalFinalizer(answer.libraryVersion).finalize(
      profile == EvalProfile.onDevice ? draft.withoutCutTexts() : draft,
      ledger,
      question: c.question,
      searchesUsed: answer.searchesUsed,
      searchCap: answer.searchCap,
      ideaMode: c.ideaMode,
    );
  }

  EvalRecord withAnswer(AgentAnswer a) => EvalRecord(
    caseId: caseId,
    engine: engine,
    profile: profile,
    level: level,
    toolCalls: toolCalls,
    toolTurns: toolTurns,
    retrieved: retrieved,
    prompted: prompted,
    draftJson: draftJson,
    answer: a,
    milliseconds: milliseconds,
    tokens: tokens,
    modelTurns: modelTurns,
  );
}

/// An analyzer for `finalize` only: no engine, no library.
AgentAnalyzer evalFinalizer(String libraryVersion) => AgentAnalyzer(
  engine: _NoEngine(),
  retriever: const _NoRetriever(),
  sections: const _NoSections(),
  libraryVersion: libraryVersion,
);

/// Asks [c] and records it. Throws [AiException] when the engine fails:
/// the question is then not measured.
Future<EvalRecord> runEvalCase(
  EvalCase c, {
  required ChatEngine engine,
  required String engineName,
  required LibraryRepository library,
  required EvalProfile profile,
  ThinkingLevel level = ThinkingLevel.snabb,
  Future<void> Function(int tokens)? pace,
}) async {
  final recorder = RecordingEngine(engine, pace: pace);
  final analyzer = evalAnalyzer(recorder, library, profile);
  final log = _ToolLog();
  for (var i = 0; i < analyzer.tools.length; i++) {
    analyzer.tools[i] = _RecordingTool(analyzer.tools[i], log);
  }
  final answer = await analyzer.ask(
    AskRequest(
      question: c.question,
      ideaMode: c.ideaMode,
      history: c.history,
      thinkingLevel: level,
      mode: profile.mode,
    ),
  );
  return EvalRecord(
    caseId: c.id,
    engine: engineName,
    profile: profile,
    level: level,
    toolCalls: log.calls,
    toolTurns: recorder.toolTurns,
    retrieved: log.ledger?.passages ?? const [],
    prompted: promptedPassages(recorder.answerPrompt ?? ''),
    draftJson: recorder.drafts.last,
    answer: answer,
    milliseconds: recorder.modelTime.elapsedMilliseconds,
    tokens: recorder.tokens,
    modelTurns: recorder.toolTurns + recorder.drafts.length,
  );
}

/// The passages in an answer prompt (`AgentPrompts.answerMessage`).
List<SeenPassage> promptedPassages(String prompt) {
  const head = 'Hämtade avsnitt (de enda du får hänvisa till):';
  final from = prompt.indexOf(head);
  if (from < 0) return const [];
  var text = prompt.substring(from + head.length);
  final end = text.lastIndexOf('\nDin sammanfattning från sökningen:\n');
  if (end >= 0) text = text.substring(0, end);
  final heads = RegExp(
    r'^\[([^\]\s]+#\d+)\] .*$',
    multiLine: true,
  ).allMatches(text).toList();
  return [
    for (final (i, m) in heads.indexed)
      (
        chunkId: m[1]!,
        text: text
            .substring(
              m.end,
              i + 1 < heads.length ? heads[i + 1].start : text.length,
            )
            .trim(),
      ),
  ];
}

Map<String, Object?> _passageToJson(Passage p) => {
  'chunkId': p.chunkId,
  'sectionId': p.sectionId,
  'sectionTitle': p.sectionTitle,
  'sectionNumber': p.sectionNumber,
  'sourceId': p.sourceId,
  'sourceTitle': p.sourceTitle,
  'page': p.page,
  'pageIndex': p.pageIndex,
  'text': p.text,
  'libraryVersion': p.libraryVersion,
};

Passage _passageFromJson(Map<String, Object?> j) => Passage(
  chunkId: j['chunkId']! as String,
  sectionId: j['sectionId']! as String,
  sectionTitle: j['sectionTitle']! as String,
  sectionNumber: j['sectionNumber'] as String?,
  sourceId: j['sourceId']! as String,
  sourceTitle: j['sourceTitle']! as String,
  page: j['page']! as String,
  pageIndex: j['pageIndex']! as int,
  text: j['text']! as String,
  libraryVersion: j['libraryVersion']! as String,
);

class _NoEngine implements ChatEngine {
  @override
  dynamic noSuchMethod(Invocation i) => throw UnsupportedError('no engine');
}

class _NoRetriever implements Retriever {
  const _NoRetriever();
  @override
  Future<List<SearchHit>> retrieve(
    String query, {
    int limit = 10,
    Set<String>? sourceIds,
  }) async => const [];
}

class _NoSections implements SectionSource {
  const _NoSections();
  @override
  LibrarySection? section(String id) => null;
  @override
  List<LibraryChunk> chunksOf(String sectionId) => const [];
  @override
  String? sourceTitle(String sourceId) => null;
}
