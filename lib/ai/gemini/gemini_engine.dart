import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../analyzer.dart';
import 'gemini_config.dart';

/// [ChatEngine] over the Gemini REST API (`models/{model}:generateContent`)
/// with `dart:io` [HttpClient]. Field names follow the generateContent
/// reference: `generationConfig.responseMimeType`, `.responseJsonSchema`,
/// `.thinkingConfig.thinkingLevel` (`LOW` / `HIGH`).
class GeminiEngine implements ChatEngine {
  GeminiEngine({
    this.apiKey = GeminiConfig.apiKey,
    this.model = GeminiConfig.model,
    Uri? baseUri,
    HttpClient Function()? httpClient,
    this.snabbTimeout = GeminiConfig.snabbTimeout,
    this.grundligTimeout = GeminiConfig.grundligTimeout,
  }) : baseUri = baseUri ?? GeminiConfig.baseUri,
       _httpClient = httpClient ?? HttpClient.new;

  /// Never log or show it.
  final String apiKey;
  final String model;
  final Uri baseUri;
  final HttpClient Function() _httpClient;
  final Duration snabbTimeout;
  final Duration grundligTimeout;

  bool get hasKey => apiKey.trim().isNotEmpty;

  @override
  Future<EngineAvailability> availability() async => hasKey
      ? const EngineAvailability.available()
      : EngineAvailability.unavailable(
          const AiException(AiErrorKind.notConfigured).message,
        );

  @override
  Future<ModelMessage> toolTurn(
    EngineConversation conversation, {
    required List<ToolSpec> tools,
    required ThinkingLevel thinking,
  }) async {
    final body = buildRequest(conversation, tools: tools, thinking: thinking);
    return parseResponse(await _post(body, thinking));
  }

  @override
  Future<String> jsonTurn(
    EngineConversation conversation, {
    required Map<String, Object?> schema,
    required ThinkingLevel thinking,
  }) async {
    final body = buildRequest(
      conversation,
      thinking: thinking,
      jsonSchema: schema,
    );
    final reply = parseResponse(await _post(body, thinking));
    if (reply.text.trim().isEmpty) {
      throw const AiException(AiErrorKind.badResponse, cause: 'empty JSON');
    }
    return reply.text;
  }

  static String thinkingLevel(ThinkingLevel t) => switch (t) {
    ThinkingLevel.snabb => 'LOW',
    ThinkingLevel.grundlig => 'HIGH',
  };

  /// The `generateContent` request body.
  Map<String, Object?> buildRequest(
    EngineConversation conversation, {
    List<ToolSpec> tools = const [],
    required ThinkingLevel thinking,
    Map<String, Object?>? jsonSchema,
  }) => {
    'systemInstruction': {
      'parts': [
        {'text': conversation.system},
      ],
    },
    'contents': [for (final m in conversation.messages) _content(m)],
    if (tools.isNotEmpty)
      'tools': [
        {
          'functionDeclarations': [
            for (final t in tools)
              {
                'name': t.name,
                'description': t.description,
                'parameters': geminiSchema(t.parameters),
              },
          ],
        },
      ],
    'generationConfig': {
      'thinkingConfig': {'thinkingLevel': thinkingLevel(thinking)},
      if (jsonSchema != null) ...{
        'responseMimeType': 'application/json',
        'responseJsonSchema': jsonSchema,
      },
    },
  };

  /// JSON Schema `type` names in Gemini's `Schema` form (`OBJECT`, …).
  static Map<String, Object?> geminiSchema(Map<String, Object?> schema) => {
    for (final e in schema.entries)
      e.key: switch (e.key) {
        'type' => (e.value as String).toUpperCase(),
        'properties' => {
          for (final p in (e.value as Map).entries)
            p.key as String: geminiSchema(
              (p.value as Map).cast<String, Object?>(),
            ),
        },
        'items' => geminiSchema((e.value as Map).cast<String, Object?>()),
        _ => e.value,
      },
  };

  Map<String, Object?> _content(EngineMessage m) => switch (m) {
    UserMessage(:final text, :final photos) => {
      'role': 'user',
      'parts': [
        {'text': text},
        for (final p in photos)
          {
            'inlineData': {
              'mimeType': p.mimeType,
              'data': base64Encode(p.bytes),
            },
          },
      ],
    },
    // Echo Gemini's own parts unchanged (thought signatures).
    ModelMessage(:final raw, :final text, :final toolCalls) => {
      'role': 'model',
      'parts': raw is List
          ? raw
          : [
              if (text.isNotEmpty) {'text': text},
              for (final c in toolCalls)
                {
                  'functionCall': {'id': ?c.id, 'name': c.name, 'args': c.args},
                },
            ],
    },
    ToolResultsMessage(:final results) => {
      'role': 'user',
      'parts': [
        for (final r in results)
          {
            'functionResponse': {
              'id': ?r.callId,
              'name': r.name,
              'response': r.response,
            },
          },
      ],
    },
  };

  /// Maps a `generateContent` response to a [ModelMessage]. Throws
  /// [AiException] for blocked or empty replies.
  static ModelMessage parseResponse(Map<String, Object?> json) {
    final feedback = json['promptFeedback'];
    if (feedback is Map && feedback['blockReason'] != null) {
      throw AiException(AiErrorKind.blocked, cause: feedback['blockReason']);
    }
    final candidates = json['candidates'];
    if (candidates is! List || candidates.isEmpty || candidates.first is! Map) {
      throw const AiException(AiErrorKind.badResponse, cause: 'no candidates');
    }
    final candidate = candidates.first as Map;
    final content = candidate['content'];
    final parts = content is Map && content['parts'] is List
        ? content['parts'] as List
        : const [];
    if (parts.isEmpty) {
      final reason = candidate['finishReason'];
      throw AiException(
        _blockedReasons.contains(reason)
            ? AiErrorKind.blocked
            : AiErrorKind.badResponse,
        cause: 'no parts, finishReason $reason',
      );
    }
    final text = StringBuffer();
    final calls = <ToolCall>[];
    for (final part in parts.whereType<Map>()) {
      final call = part['functionCall'];
      if (call is Map && call['name'] is String) {
        calls.add(
          ToolCall(
            id: call['id'] is String ? call['id'] as String : null,
            name: call['name'] as String,
            args: call['args'] is Map
                ? (call['args'] as Map).cast<String, Object?>()
                : const {},
          ),
        );
      } else if (part['text'] is String && part['thought'] != true) {
        text.write(part['text']);
      }
    }
    return ModelMessage(text: text.toString(), toolCalls: calls, raw: parts);
  }

  static const _blockedReasons = {
    'SAFETY',
    'RECITATION',
    'BLOCKLIST',
    'PROHIBITED_CONTENT',
    'SPII',
    'IMAGE_SAFETY',
  };

  /// The longest wait for one retry after HTTP 429.
  static const maxRetryDelay = Duration(seconds: 30);

  Future<Map<String, Object?>> _post(
    Map<String, Object?> body,
    ThinkingLevel thinking,
  ) async {
    try {
      return await _postOnce(body, thinking);
    } on AiException catch (e) {
      // One retry when the service says how long to wait (quota per minute).
      final delay = e.cause is Duration ? e.cause as Duration : null;
      if (e.kind != AiErrorKind.rateLimited || delay == null) rethrow;
      await Future<void>.delayed(delay);
      return _postOnce(body, thinking);
    }
  }

  /// The `retryDelay` of a 429 body (e.g. `"17s"`), if at most
  /// [maxRetryDelay].
  static Duration? retryDelay(String body) {
    final m = RegExp(r'"retryDelay"\s*:\s*"(\d+(?:\.\d+)?)s"').firstMatch(body);
    if (m == null) return null;
    final ms = (double.parse(m.group(1)!) * 1000).round();
    final d = Duration(milliseconds: ms);
    return d <= maxRetryDelay ? d : null;
  }

  Future<Map<String, Object?>> _postOnce(
    Map<String, Object?> body,
    ThinkingLevel thinking,
  ) async {
    if (!hasKey) throw const AiException(AiErrorKind.notConfigured);
    final uri = baseUri.resolve('models/$model:generateContent');
    final timeout = thinking == ThinkingLevel.grundlig
        ? grundligTimeout
        : snabbTimeout;
    final client = _httpClient()
      ..connectionTimeout = GeminiConfig.connectTimeout;
    try {
      final (status, text) = await () async {
        final request = await client.postUrl(uri);
        request.headers.contentType = ContentType.json;
        request.headers.set('x-goog-api-key', apiKey);
        request.add(utf8.encode(jsonEncode(body)));
        final response = await request.close();
        final text = await response.transform(utf8.decoder).join();
        return (response.statusCode, text);
      }().timeout(timeout);
      if (status == 429) {
        throw AiException(
          AiErrorKind.rateLimited,
          cause: retryDelay(text) ?? 'HTTP 429',
        );
      }
      if (status != 200) {
        throw AiException(_kindFor(status), cause: 'HTTP $status');
      }
      final decoded = jsonDecode(text);
      if (decoded is! Map) throw const FormatException('not an object');
      return decoded.cast<String, Object?>();
    } on AiException {
      rethrow;
    } on TimeoutException catch (e) {
      throw AiException(AiErrorKind.timeout, cause: e);
    } on SocketException catch (e) {
      throw AiException(AiErrorKind.noConnection, cause: e);
    } on HandshakeException catch (e) {
      throw AiException(AiErrorKind.noConnection, cause: e);
    } on HttpException catch (e) {
      throw AiException(AiErrorKind.serviceError, cause: e);
    } on FormatException catch (e) {
      throw AiException(AiErrorKind.badResponse, cause: e);
    } finally {
      client.close(force: true);
    }
  }

  static AiErrorKind _kindFor(int status) => switch (status) {
    401 || 403 => AiErrorKind.accessDenied,
    429 => AiErrorKind.rateLimited,
    400 => AiErrorKind.badResponse,
    _ => AiErrorKind.serviceError,
  };
}
