import 'package:flutter_edge_ai/flutter_edge_ai.dart' as edge;

import '../analyzer.dart';
import '../gemma_service.dart';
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

  @override
  Future<GemmaReply> generate(GemmaRequest request) async {
    final model = await _service.loadModel(supportImage: request.hasPhotos);
    final schema = request.jsonSchema;
    final chat = await model.openChat(
      systemInstruction: request.system,
      maxOutputTokens: 1024,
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

  static ToolCall _toCall(edge.FunctionCallResponse c) => ToolCall(
    id: c.id,
    name: c.name,
    args: Map<String, Object?>.from(c.args),
  );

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
