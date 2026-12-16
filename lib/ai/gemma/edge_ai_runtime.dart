import 'dart:async';

import 'package:flutter_edge_ai/flutter_edge_ai.dart' as edge;

import '../../agent/prompt_budget.dart';
import '../../diagnostics/diag_log.dart';

import '../analyzer.dart';
import '../gemma_service.dart';
import '../gemma_settings.dart';
import 'gemma_runtime.dart';

/// [GemmaRuntime] over flutter_edge_ai (LiteRT-LM, Gemma 4 E2B).
///
/// Written against the 2.8.0 API but never run: it needs an arm64 phone.
/// Each turn opens a fresh chat, replays the conversation, generates once
/// and closes the chat, so the agent loop in `AgentAnalyzer` stays in
/// charge of the tool rounds.
class EdgeAiGemmaRuntime implements GemmaRuntime {
  EdgeAiGemmaRuntime({GemmaService? service})
    : _service = service ?? GemmaService.instance;

  final GemmaService _service;

  @override
  bool get isSupportedHere => _service.isSupportedHere;

  @override
  Future<bool> isInstalled() => _service.isDownloaded();

  /// The cap on generated tokens per turn. `PromptBudget` reserves the
  /// same amount, and the on-device answer schema is bounded to fit in it.
  static const maxOutputTokens = 1024;

  @override
  Future<GemmaReply> generate(GemmaRequest request) async {
    final phase = request.jsonSchema == null ? 'sökfas' : 'svarsfas';
    final edge.InferenceModel model;
    try {
      model = await _service.loadModel(supportImage: request.hasPhotos);
    } catch (e) {
      final ex = AiException(
        AiErrorKind.modelLoadFailed,
        cause: e,
        code: 'GEMMA-LADDNING',
      );
      logFailure(phase, ex);
      throw ex;
    }
    log(describeTurn(request, GemmaSettings.instance.contextTokens));
    final watch = Stopwatch()..start();
    try {
      final reply = await _generate(model, request);
      log(
        '$phase klar på ${watch.elapsedMilliseconds} ms: '
        '${reply.text.length} tecken, ${reply.toolCalls.length} verktygsanrop',
      );
      return reply;
    } catch (e) {
      final ex = mapError(e);
      logFailure('$phase efter ${watch.elapsedMilliseconds} ms', ex);
      throw ex;
    }
  }

  static const modelId = 'gemma-4-e2b-it (LiteRT-LM)';

  /// One line about a turn: sizes and settings, never the text.
  static String describeTurn(GemmaRequest request, int contextTokens) {
    final conversation = EngineConversation(
      system: request.system,
      messages: request.messages,
    );
    final tokens =
        PromptBudget.estimate(request.system) +
        PromptBudget.conversationTokens(conversation) +
        (request.tools.isEmpty ? 0 : PromptBudget.specsTokens(request.tools)) +
        (request.jsonSchema == null
            ? 0
            : PromptBudget.schemaTokens(request.jsonSchema!));
    return '${request.jsonSchema == null ? 'sökfas' : 'svarsfas'}: '
        '$modelId, AI-minne $contextTokens, prompt ca $tokens token '
        '(${request.system.length + _messageChars(request.messages)} tecken, '
        '${request.messages.length} meddelanden), utdatatak $maxOutputTokens, '
        'tänkande ${request.thinking ? 'på' : 'av'}, '
        'verktyg ${request.tools.length}';
  }

  /// Logs [e] with its kind, code and the runtime exception's type and
  /// message (never prompt or reply text).
  static void logFailure(String phase, AiException e) => DiagLog.instance.error(
    'ShelterGemma',
    '$phase misslyckades: ${e.kind.name} kod ${e.code}'
        '${e.cause == null ? '' : ', ${describe(e.cause!)}'}',
  );

  Future<GemmaReply> _generate(
    edge.InferenceModel model,
    GemmaRequest request,
  ) async {
    final schema = request.jsonSchema;
    final chat = await model.openChat(
      systemInstruction: request.system,
      maxOutputTokens: maxOutputTokens,
      modelType: edge.ModelType.gemma4,
      supportImage: request.hasPhotos ? true : null,
      tools: [
        for (final t in request.tools)
          edge.Tool(
            name: t.name,
            description: t.description,
            parameters: t.parameters,
          ),
      ],
      supportsFunctionCalls: request.tools.isNotEmpty,
      enableThinking: request.thinking,
      responseFormat: schema == null
          ? null
          : edge.ResponseFormat.jsonSchema(schema),
    );
    try {
      for (final m in request.messages) {
        for (final message in _toMessages(m)) {
          await chat.addQuery(message);
        }
      }
      final text = StringBuffer();
      final calls = <ToolCall>[];
      await for (final r in chat.generateChatResponseAsync()) {
        switch (r) {
          case edge.TextResponse(:final token):
            text.write(token);
          case edge.FunctionCallResponse():
            calls.add(_toCall(r));
          case edge.ParallelFunctionCallResponse(calls: final all):
            calls.addAll(all.map(_toCall));
          case edge.ThinkingResponse():
            break; // Thoughts are never shown.
        }
      }
      return GemmaReply(text: text.toString(), toolCalls: calls);
    } finally {
      await chat.close();
    }
  }

  /// A runtime failure as an [AiException] with a specific kind and a
  /// short code the user can report.
  static AiException mapError(Object e) {
    AiException ex(AiErrorKind kind, String code) =>
        AiException(kind, cause: e, code: code);
    return switch (e) {
      AiException() => e,
      edge.ContextLimitException() => ex(
        AiErrorKind.contextFull,
        'GEMMA-KONTEXT',
      ),
      edge.IncompleteStructuredOutputException(:final end) => switch (end) {
        edge.TurnEnd.outputLimit => ex(AiErrorKind.replyTooLong, 'GEMMA-LÄNGD'),
        edge.TurnEnd.contextLimit => ex(
          AiErrorKind.contextFull,
          'GEMMA-KONTEXT',
        ),
        _ => ex(AiErrorKind.onDeviceError, 'GEMMA-AVBRUTEN'),
      },
      edge.NonConformingStructuredOutputException() => ex(
        AiErrorKind.badResponse,
        'GEMMA-JSON',
      ),
      edge.ResponseFormatUnsupportedException() ||
      ArgumentError() => ex(AiErrorKind.onDeviceError, 'GEMMA-FORMAT'),
      TimeoutException() => ex(AiErrorKind.timeout, 'GEMMA-TID'),
      StateError() => ex(AiErrorKind.onDeviceError, 'GEMMA-STÄNGD'),
      _ when _looksLikeContextFull('$e') => ex(
        AiErrorKind.contextFull,
        'GEMMA-KONTEXT',
      ),
      _ => ex(AiErrorKind.onDeviceError, 'GEMMA-FEL'),
    };
  }

  static bool _looksLikeContextFull(String s) {
    final t = s.toLowerCase();
    return (t.contains('context') || t.contains('token')) &&
        (t.contains('full') ||
            t.contains('exceed') ||
            t.contains('too long') ||
            t.contains('does not fit'));
  }

  /// The exception's type and message, cut short. Never the prompt or the
  /// reply (structured-output errors keep those in other fields).
  static String describe(Object e) {
    final text = switch (e) {
      edge.ContextLimitException(:final message) => message,
      edge.StructuredOutputException(:final message) => message,
      _ => '$e',
    };
    final short = text.length > 300 ? '${text.substring(0, 300)} …' : text;
    return '${e.runtimeType}: $short';
  }

  /// One line in the diagnostic log (mirrored to logcat). Only sizes,
  /// phases and exception types: no user text, no keys.
  static void log(String line) => DiagLog.instance.info('ShelterGemma', line);

  static int _messageChars(List<EngineMessage> messages) => messages.fold(
    0,
    (n, m) =>
        n +
        switch (m) {
          UserMessage(:final text) => text.length,
          ModelMessage(:final text) => text.length,
          ToolResultsMessage(:final results) => results.fold(
            0,
            (k, r) => k + '${r.response}'.length,
          ),
        },
  );

  static ToolCall _toCall(edge.FunctionCallResponse c) =>
      ToolCall(id: c.id, name: c.name, args: Map<String, Object?>.from(c.args));

  static List<edge.Message> _toMessages(EngineMessage m) => switch (m) {
    UserMessage(:final text, :final photos) => [
      photos.isEmpty
          ? edge.Message.text(text: text, isUser: true)
          : edge.Message.withImages(
              text: text,
              imageBytes: [for (final p in photos) p.bytes],
              isUser: true,
            ),
    ],
    ModelMessage(:final text, :final toolCalls) => [
      toolCalls.isEmpty
          ? edge.Message.text(text: text)
          : edge.Message.toolCall(
              calls: [
                for (final c in toolCalls)
                  edge.FunctionCallResponse(
                    name: c.name,
                    args: Map<String, dynamic>.from(c.args),
                    id: c.id,
                  ),
              ],
            ),
    ],
    ToolResultsMessage(:final results) => [
      for (final r in results)
        edge.Message.toolResponse(
          toolName: r.name,
          response: r.response,
          toolCallId: r.callId,
        ),
    ],
  };
}
