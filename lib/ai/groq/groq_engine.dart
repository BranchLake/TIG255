import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../diagnostics/diag_log.dart';
import '../analyzer.dart';
import 'groq_config.dart';

/// [ChatEngine] over Groq's OpenAI-compatible chat completions API
/// (`POST /openai/v1/chat/completions`) with `dart:io` [HttpClient].
///
/// - Tool turns send `tools`; the model answers with `tool_calls`, whose
///   `arguments` is a JSON string. Results go back as `role: "tool"`
///   messages with the call's `tool_call_id`.
/// - JSON turns send `response_format: json_schema` without tools (Groq
///   can't combine them). Not strict: strict mode needs every field
///   required, and the agent validates the JSON anyway.
/// - [ThinkingLevel] maps to `reasoning_effort` (`low` / `high`). The
///   reasoning comes back in `message.reasoning` and is not shown.
/// - Photos: no production Groq model takes images, so a question with a
///   photo fails with [AiErrorKind.notConfigured] instead of being answered
///   as if the photo weren't there.
class GroqEngine implements ChatEngine {
  GroqEngine({
    this.apiKey = GroqConfig.apiKey,
    this.model = GroqConfig.model,
    Uri? baseUri,
    HttpClient Function()? httpClient,
    this.snabbTimeout = GroqConfig.snabbTimeout,
    this.grundligTimeout = GroqConfig.grundligTimeout,
    this.serviceRetryDelay = GroqConfig.serviceRetryDelay,
  }) : baseUri = baseUri ?? GroqConfig.baseUri,
       _httpClient = httpClient ?? HttpClient.new;

  /// Never log or show it.
  final String apiKey;
  final String model;
  final Uri baseUri;
  final HttpClient Function() _httpClient;
  final Duration snabbTimeout;
  final Duration grundligTimeout;
  final Duration serviceRetryDelay;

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

  static String reasoningEffort(ThinkingLevel t) => switch (t) {
    ThinkingLevel.snabb => 'low',
    ThinkingLevel.grundlig => 'high',
  };

  /// The chat completions request body. Throws [AiException] when the
  /// conversation has photos.
  Map<String, Object?> buildRequest(
    EngineConversation conversation, {
    List<ToolSpec> tools = const [],
    required ThinkingLevel thinking,
    Map<String, Object?>? jsonSchema,
  }) => {
    'model': model,
    'messages': [
      {'role': 'system', 'content': conversation.system},
      for (final m in conversation.messages) ..._messages(m),
    ],
    if (tools.isNotEmpty) ...{
      'tools': [
        for (final t in tools)
          {
            'type': 'function',
            'function': {
              'name': t.name,
              'description': t.description,
              'parameters': t.parameters,
            },
          },
      ],
      'tool_choice': 'auto',
    },
    if (jsonSchema != null)
      'response_format': {
        'type': 'json_schema',
        'json_schema': {
          'name': 'answer',
          'strict': false,
          'schema': jsonSchema,
        },
      },
    'reasoning_effort': reasoningEffort(thinking),
  };

  List<Map<String, Object?>> _messages(EngineMessage m) => switch (m) {
    UserMessage(:final text, :final photos) =>
      photos.isEmpty
          ? [
              {'role': 'user', 'content': text},
            ]
          : throw const AiException(
              AiErrorKind.notConfigured,
              cause: 'the Groq model takes no images',
            ),
    // Echo the assistant message as Groq sent it (its tool call ids).
    ModelMessage(:final raw, :final text, :final toolCalls) => [
      raw is Map<String, Object?>
          ? raw
          : {
              'role': 'assistant',
              'content': text,
              if (toolCalls.isNotEmpty)
                'tool_calls': [
                  for (final c in toolCalls)
                    {
                      'id': c.id,
                      'type': 'function',
                      'function': {
                        'name': c.name,
                        'arguments': jsonEncode(c.args),
                      },
                    },
                ],
            },
    ],
    ToolResultsMessage(:final results) => [
      for (final r in results)
        {
          'role': 'tool',
          'tool_call_id': r.callId,
          'content': jsonEncode(r.response),
        },
    ],
  };

  /// Maps a chat completions response to a [ModelMessage]. Throws
  /// [AiException] for blocked or empty replies.
  static ModelMessage parseResponse(Map<String, Object?> json) {
    final choices = json['choices'];
    if (choices is! List || choices.isEmpty || choices.first is! Map) {
      throw const AiException(AiErrorKind.badResponse, cause: 'no choices');
    }
    final choice = choices.first as Map;
    if (choice['finish_reason'] == 'content_filter') {
      throw const AiException(AiErrorKind.blocked, cause: 'content_filter');
    }
    final message = choice['message'];
    if (message is! Map) {
      throw const AiException(AiErrorKind.badResponse, cause: 'no message');
    }
    final text = message['content'] is String
        ? message['content'] as String
        : '';
    final calls = <ToolCall>[];
    final rawCalls = message['tool_calls'];
    if (rawCalls is List) {
      for (final c in rawCalls.whereType<Map>()) {
        final f = c['function'];
        if (f is! Map || f['name'] is! String) continue;
        calls.add(
          ToolCall(
            id: c['id'] is String ? c['id'] as String : null,
            name: f['name'] as String,
            args: _arguments(f['arguments']),
          ),
        );
      }
    }
    if (text.trim().isEmpty && calls.isEmpty) {
      throw AiException(
        AiErrorKind.badResponse,
        cause: 'empty message, finish_reason ${choice['finish_reason']}',
      );
    }
    // Echo back only what Groq accepts in an assistant message: not the
    // reasoning.
    final raw = <String, Object?>{
      'role': 'assistant',
      'content': message['content'],
      if (rawCalls is List && rawCalls.isNotEmpty) 'tool_calls': rawCalls,
    };
    return ModelMessage(text: text, toolCalls: calls, raw: raw);
  }

  /// `arguments` is a JSON string. Unparseable arguments become `{}`, so
  /// the tool reports the missing argument instead of the turn failing.
  static Map<String, Object?> _arguments(Object? arguments) {
    if (arguments is Map) return arguments.cast<String, Object?>();
    if (arguments is! String || arguments.trim().isEmpty) return const {};
    try {
      final decoded = jsonDecode(arguments);
      return decoded is Map ? decoded.cast<String, Object?>() : const {};
    } on FormatException {
      return const {};
    }
  }

  Future<Map<String, Object?>> _post(
    Map<String, Object?> body,
    ThinkingLevel thinking,
  ) async {
    try {
      return await _postWithRetry(body, thinking);
    } on AiException catch (e) {
      // HTTP errors are logged where they happen; this adds the rest
      // (timeout, no connection, bad JSON). Never the key or user text.
      if (e.code == null) {
        DiagLog.instance.warn(
          _tag,
          '$model, resonemang ${reasoningEffort(thinking)}: ${e.kind.name}'
          '${e.cause is String || e.cause == null ? '' : ', ${e.cause.runtimeType}'}',
        );
      }
      rethrow;
    }
  }

  Future<Map<String, Object?>> _postWithRetry(
    Map<String, Object?> body,
    ThinkingLevel thinking,
  ) async {
    try {
      return await _postOnce(body, thinking);
    } on AiException catch (e) {
      final Duration delay;
      if (e.kind == AiErrorKind.rateLimited && e.cause is Duration) {
        delay = e.cause as Duration;
      } else if (e.kind == AiErrorKind.serviceError) {
        delay = serviceRetryDelay;
      } else {
        rethrow;
      }
      await Future<void>.delayed(delay);
      return _postOnce(body, thinking);
    }
  }

  /// A `retry-after` header in seconds, if at most
  /// [GroqConfig.maxRetryDelay].
  static Duration? retryAfter(String? header) {
    final d = _headerWait(header);
    return d != null && d <= GroqConfig.maxRetryDelay ? d : null;
  }

  static Duration? _headerWait(String? header) {
    final seconds = double.tryParse(header?.trim() ?? '');
    if (seconds == null || seconds < 0) return null;
    return Duration(milliseconds: (seconds * 1000).round());
  }

  /// How long a 429 says to wait, however long: the `retry-after` header
  /// in seconds, else "Please try again in 1h2m3.5s" (or `452ms`) in the
  /// body. Null when neither says.
  static Duration? waitFor(String body, [String? header]) {
    final fromHeader = _headerWait(header);
    if (fromHeader != null) return fromHeader;
    final m = RegExp(
      r'try again in\s+((?:\d+(?:\.\d+)?(?:ms|h|m|s))+)',
      caseSensitive: false,
    ).firstMatch(body);
    if (m == null) return null;
    var ms = 0.0;
    for (final p in RegExp(
      r'(\d+(?:\.\d+)?)(ms|h|m|s)',
    ).allMatches(m.group(1)!)) {
      final n = double.parse(p.group(1)!);
      ms += switch (p.group(2)) {
        'h' => n * 3600000,
        'm' => n * 60000,
        's' => n * 1000,
        _ => n,
      };
    }
    return Duration(milliseconds: ms.round());
  }

  Future<Map<String, Object?>> _postOnce(
    Map<String, Object?> body,
    ThinkingLevel thinking,
  ) async {
    if (!hasKey) throw const AiException(AiErrorKind.notConfigured);
    final uri = baseUri.resolve('chat/completions');
    final timeout = thinking == ThinkingLevel.grundlig
        ? grundligTimeout
        : snabbTimeout;
    final client = _httpClient()..connectionTimeout = GroqConfig.connectTimeout;
    try {
      final (status, text, retry) = await () async {
        final request = await client.postUrl(uri);
        request.headers.contentType = ContentType.json;
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $apiKey');
        request.add(utf8.encode(jsonEncode(body)));
        final response = await request.close();
        final text = await response.transform(utf8.decoder).join();
        return (
          response.statusCode,
          text,
          response.headers.value('retry-after'),
        );
      }().timeout(timeout);
      if (status != 200) {
        final kind = kindFor(status, text, retry);
        // Status and kind only: never the key or the user's text.
        DiagLog.instance.warn(_tag, '$model HTTP $status ${kind.name}');
        throw AiException(
          kind,
          // A short wait is retried once; a used-up quota's wait tells
          // QuotaTracker when to try Groq again. A 413 is never retried:
          // the same request is too large again.
          cause: switch (kind) {
            AiErrorKind.rateLimited when status == 429 =>
              retryAfter(retry) ?? 'HTTP 429',
            AiErrorKind.quotaExhausted => waitFor(text, retry) ?? 'HTTP 429',
            _ => 'HTTP $status',
          },
          code: '$status',
        );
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

  static const _tag = 'Groq';

  /// The error kind of a non-200 reply. 404 means the model is gone.
  ///
  /// - A 429 is [AiErrorKind.quotaExhausted] when waiting a minute does not
  ///   help: a per-day limit (`… per day (TPD)` / `(RPD)` in the body), or
  ///   a wait ([waitFor]) of [GroqConfig.quotaWaitThreshold] or more.
  ///   Otherwise [AiErrorKind.rateLimited].
  /// - A 413 ("Request too large … tokens per minute (TPM)") is
  ///   [AiErrorKind.rateLimited] too, so the next engine takes the step:
  ///   the request is over Groq's per-minute token limit.
  static AiErrorKind kindFor(
    int status, [
    String body = '',
    String? retryAfterHeader,
  ]) => switch (status) {
    401 || 403 => AiErrorKind.accessDenied,
    404 => AiErrorKind.modelUnavailable,
    429
        when RegExp(
          r'per day|\((?:TPD|RPD)\)',
          caseSensitive: false,
        ).hasMatch(body) =>
      AiErrorKind.quotaExhausted,
    429
        when (waitFor(body, retryAfterHeader) ?? Duration.zero) >=
            GroqConfig.quotaWaitThreshold =>
      AiErrorKind.quotaExhausted,
    429 || 413 => AiErrorKind.rateLimited,
    400 || 422 => AiErrorKind.badResponse,
    _ => AiErrorKind.serviceError,
  };
}
