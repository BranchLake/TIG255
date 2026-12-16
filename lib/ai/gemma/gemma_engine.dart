import 'dart:convert';

import '../../language.dart';
import '../analyzer.dart';
import 'gemma_runtime.dart';

/// [ChatEngine] for Gemma 4 E2B on the phone (README §3, Issue #7).
///
/// Native tool calling comes from the runtime. When the model writes a
/// tool call as JSON text instead, [parseToolCalls] picks it up, so the
/// agent loop works either way.
class GemmaEngine implements ChatEngine {
  GemmaEngine(this.runtime);

  final GemmaRuntime runtime;

  static String get unsupportedText =>
      tr('Stöds inte på den här enheten', 'Not supported on this device');
  static String get notInstalledText => tr(
    'Stöds inte på den här enheten: AI-modellen är inte nedladdad.',
    'Not supported on this device: the AI model is not downloaded.',
  );

  @override
  Future<EngineAvailability> availability() async {
    try {
      if (!runtime.isSupportedHere) {
        return EngineAvailability.unavailable(unsupportedText);
      }
      if (!await runtime.isInstalled()) {
        return EngineAvailability.unavailable(notInstalledText);
      }
      return const EngineAvailability.available();
    } catch (_) {
      return EngineAvailability.unavailable(unsupportedText);
    }
  }

  @override
  Future<ModelMessage> toolTurn(
    EngineConversation conversation, {
    required List<ToolSpec> tools,
    required ThinkingLevel thinking,
  }) async {
    final reply = await _run(
      GemmaRequest(
        system: conversation.system,
        messages: conversation.messages,
        tools: tools,
        // Snabb: thinking off. Grundlig: on.
        thinking: thinking == ThinkingLevel.grundlig,
      ),
    );
    var calls = reply.toolCalls;
    var text = reply.text;
    if (calls.isEmpty && tools.isNotEmpty) {
      final parsed = parseToolCalls(text, {for (final t in tools) t.name});
      if (parsed.isNotEmpty) {
        calls = parsed;
        text = '';
      }
    }
    return ModelMessage(text: text, toolCalls: calls);
  }

  @override
  Future<String> jsonTurn(
    EngineConversation conversation, {
    required Map<String, Object?> schema,
    required ThinkingLevel thinking,
  }) async {
    // The package refuses a response format together with thinking, so
    // the JSON turn always runs with thinking off.
    final reply = await _run(
      GemmaRequest(
        system: conversation.system,
        messages: conversation.messages,
        jsonSchema: schema,
      ),
    );
    final json = extractJson(reply.text);
    if (json == null) {
      throw AiException(AiErrorKind.badResponse, cause: reply.text);
    }
    return json;
  }

  Future<GemmaReply> _run(GemmaRequest request) async {
    try {
      return await runtime.generate(request);
    } on AiException {
      rethrow;
    } catch (e) {
      // The runtime maps what it knows; anything else is still the phone's
      // model failing, not an online service.
      throw AiException(AiErrorKind.onDeviceError, cause: e, code: 'GEMMA-FEL');
    }
  }

  /// Reads tool calls written as JSON text: `{"name":..,"arguments":{..}}`,
  /// `{"tool_call":{..}}`, `{"tool_calls":[..]}` or a bare array. Only
  /// names in [known] count. Returns an empty list for anything else.
  static List<ToolCall> parseToolCalls(String text, Set<String> known) {
    final json = extractJson(text, allowArray: true);
    if (json == null) return const [];
    Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException {
      return const [];
    }
    final items = <Object?>[];
    void collect(Object? v) {
      if (v is List) {
        v.forEach(collect);
      } else if (v is Map) {
        final inner = v['tool_calls'] ?? v['tool_call'] ?? v['function_call'];
        if (inner != null) {
          collect(inner);
        } else {
          items.add(v);
        }
      }
    }

    collect(decoded);
    final calls = <ToolCall>[];
    for (final item in items) {
      if (item is! Map) continue;
      final fn = item['function'];
      final src = fn is Map ? fn : item;
      final name = src['name'];
      if (name is! String || !known.contains(name)) continue;
      var args = src['arguments'] ?? src['args'] ?? src['parameters'];
      if (args is String) {
        try {
          args = jsonDecode(args);
        } on FormatException {
          args = null;
        }
      }
      calls.add(
        ToolCall(
          id: item['id'] as String?,
          name: name,
          args: args is Map ? Map<String, Object?>.from(args) : const {},
        ),
      );
    }
    return calls;
  }

  /// The first JSON object (or array) in [text], also when wrapped in a
  /// markdown code fence or text. Null when there is none.
  static String? extractJson(String text, {bool allowArray = false}) {
    var t = text.trim();
    final fence = RegExp(r'```(?:json)?\s*([\s\S]*?)```').firstMatch(t);
    if (fence != null) t = fence.group(1)!.trim();
    final opens = allowArray ? '{[' : '{';
    final start = t.indexOf(RegExp('[${RegExp.escape(opens)}]'));
    if (start < 0) return null;
    final close = t[start] == '{' ? '}' : ']';
    final end = t.lastIndexOf(close);
    if (end <= start) return null;
    final candidate = t.substring(start, end + 1);
    try {
      jsonDecode(candidate);
      return candidate;
    } on FormatException {
      return null;
    }
  }
}
