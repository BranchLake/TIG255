import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../diagnostics/diag_log.dart';
import '../analyzer.dart';
import 'gemini_config.dart';

/// [ChatEngine] over the Gemini REST API (`models/{model}:generateContent`)
/// with `dart:io` [HttpClient]. Field names follow the generateContent
/// reference: `generationConfig.responseMimeType`, `.responseJsonSchema`,
/// `.thinkingConfig.thinkingLevel` (`LOW` / `HIGH`).
///
/// When [model] is overloaded, a call is retried once: an HTTP 5xx on
/// [model] after [serviceRetryDelay], then on [fallbackModel]; a timeout
/// straight on [fallbackModel] (waiting out a hung model again costs a whole
/// timeout). After such a failure, calls go to [fallbackModel] for
/// [fallbackCooldown]. Thought signatures from one model are accepted by
/// the other, so a question may switch models between rounds.
class GeminiEngine implements ChatEngine {
  GeminiEngine({
    this.apiKey = GeminiConfig.apiKey,
    this.model = GeminiConfig.model,
    this.fallbackModel = GeminiConfig.fallbackModel,
    Uri? baseUri,
    HttpClient Function()? httpClient,
    this.snabbTimeout = GeminiConfig.snabbTimeout,
    this.grundligTimeout = GeminiConfig.grundligTimeout,
    this.serviceRetryDelay = GeminiConfig.serviceRetryDelay,
    this.fallbackCooldown = GeminiConfig.fallbackCooldown,
    DateTime Function()? now,
  }) : baseUri = baseUri ?? GeminiConfig.baseUri,
       _httpClient = httpClient ?? HttpClient.new,
       _now = now ?? DateTime.now;

  /// Never log or show it.
  final String apiKey;
  final String model;

  /// Null (or equal to [model]) turns the fallback off.
  final String? fallbackModel;
  final Uri baseUri;
  final HttpClient Function() _httpClient;
  final Duration snabbTimeout;
  final Duration grundligTimeout;
  final Duration serviceRetryDelay;
  final Duration fallbackCooldown;
  final DateTime Function() _now;

  /// Until then, calls skip [model] and go to [fallbackModel].
  DateTime? _primaryDownUntil;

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

  /// Gemini's documented placeholder signature for a function call it did
  /// not make (here: one Groq made earlier in the same question).
  static const foreignCallSignature = 'skip_thought_signature_validator';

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
    // Echo Gemini's own parts unchanged (thought signatures). A message
    // from another engine (Groq, via RoutingEngine) is rebuilt; its first
    // function call gets the placeholder signature Gemini accepts for
    // calls it didn't make itself.
    ModelMessage(:final raw, :final text, :final toolCalls) => {
      'role': 'model',
      'parts': raw is List
          ? raw
          : [
              if (text.isNotEmpty) {'text': text},
              for (final (i, c) in toolCalls.indexed)
                {
                  'functionCall': {'id': ?c.id, 'name': c.name, 'args': c.args},
                  if (i == 0) 'thoughtSignature': foreignCallSignature,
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
    final fallback = fallbackModel;
    if (fallback == null || fallback == model) {
      return _postModel(model, body, thinking, retryTimeout: true);
    }
    final downUntil = _primaryDownUntil;
    if (downUntil != null && _now().isBefore(downUntil)) {
      _log.info(
        _tag,
        '${_phase(body)}: $model vilar efter ett fel, går till $fallback',
      );
      return _postModel(fallback, body, thinking, retryTimeout: false);
    }
    try {
      return await _postModel(model, body, thinking, retryTimeout: false);
    } on AiException catch (e) {
      if (!_fallbackKinds.contains(e.kind)) rethrow;
      _primaryDownUntil = _now().add(fallbackCooldown);
      _log.warn(
        _tag,
        '${_phase(body)}: $model gav ${e.kind.name}${e.code == null ? '' : ' kod ${e.code}'}, '
        'reservmodellen $fallback används i ${fallbackCooldown.inMinutes} min',
      );
      try {
        return await _postModel(
          fallback,
          body,
          thinking,
          retryTimeout: false,
          retryServiceError: false,
        );
      } on AiException catch (f) {
        // The fallback's error wins; both codes are kept for reports.
        final codes = [?e.code, ?f.code];
        _log.error(
          _tag,
          '${_phase(body)}: reservmodellen $fallback gav också fel: '
          '${f.kind.name}${f.code == null ? '' : ' kod ${f.code}'}',
        );
        throw AiException(
          f.kind,
          cause: f.cause,
          code: codes.isEmpty ? null : codes.join(', '),
        );
      }
    }
  }

  /// Failures of one model that the other model may not have: its own
  /// quota, its own overload, a retired id.
  static const _fallbackKinds = {
    AiErrorKind.serviceError,
    AiErrorKind.timeout,
    AiErrorKind.quotaExhausted,
    AiErrorKind.modelUnavailable,
  };

  /// One call to [model] with its retries: HTTP 429 with a short
  /// `retryDelay` once, HTTP 5xx once if [retryServiceError], a timeout
  /// once if [retryTimeout].
  Future<Map<String, Object?>> _postModel(
    String model,
    Map<String, Object?> body,
    ThinkingLevel thinking, {
    required bool retryTimeout,
    bool retryServiceError = true,
  }) async {
    try {
      return await _postOnce(model, body, thinking);
    } on AiException catch (e) {
      final Duration delay;
      if (e.kind == AiErrorKind.rateLimited && e.cause is Duration) {
        // The service says how long to wait (quota per minute).
        delay = e.cause as Duration;
      } else if (e.kind == AiErrorKind.serviceError && retryServiceError) {
        delay = serviceRetryDelay;
      } else if (e.kind == AiErrorKind.timeout && retryTimeout) {
        delay = Duration.zero;
      } else {
        rethrow;
      }
      await Future<void>.delayed(delay);
      return _postOnce(model, body, thinking);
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

  static const _tag = 'Gemini';
  static DiagLog get _log => DiagLog.instance;

  static String _phase(Map<String, Object?> body) {
    final config = body['generationConfig'];
    return config is Map && config.containsKey('responseJsonSchema')
        ? 'svarsfas'
        : 'sökfas';
  }

  /// [_send], with every failure logged: model, phase, thinking level,
  /// kind and code. Never the key or the request text.
  Future<Map<String, Object?>> _postOnce(
    String model,
    Map<String, Object?> body,
    ThinkingLevel thinking,
  ) async {
    try {
      return await _send(model, body, thinking);
    } on AiException catch (e) {
      _log.warn(
        _tag,
        '${_phase(body)}: $model, tänkande ${thinkingLevel(thinking)}: '
        '${e.kind.name}${e.code == null ? '' : ' kod ${e.code}'}'
        '${e.cause is String ? '' : ', ${e.cause.runtimeType}'}',
      );
      rethrow;
    }
  }

  Future<Map<String, Object?>> _send(
    String model,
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
      if (status != 200) {
        final kind = kindFor(status, text);
        // Status and quota id only: never the key or the user's text.
        final quota = RegExp(r'"quotaId"\s*:\s*"([\w-]+)"').firstMatch(text);
        _log.warn(
          _tag,
          '$model HTTP $status ${kind.name}'
          '${quota == null ? '' : ' ${quota.group(1)}'}',
        );
        throw AiException(
          kind,
          cause: kind == AiErrorKind.rateLimited
              ? retryDelay(text) ?? 'HTTP 429'
              : 'HTTP $status',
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

  /// The error kind of a non-200 reply. A 429 is
  /// [AiErrorKind.quotaExhausted] when waiting a minute does not help:
  ///
  /// 1. its quota is per day (`GenerateRequestsPerDay…` in the body);
  /// 2. or it names no per-minute quota and no `retryDelay`, and says the
  ///    credits, the billing or the quota are used up ([_usedUpText]).
  ///
  /// Every other 429 is [AiErrorKind.rateLimited]. (Gemini's per-minute
  /// 429 also says "check your plan and billing details", hence step 2's
  /// conditions.)
  static AiErrorKind kindFor(int status, [String body = '']) =>
      switch (status) {
        401 || 403 => AiErrorKind.accessDenied,
        404 => AiErrorKind.modelUnavailable,
        429 when RegExp(r'"quotaId"\s*:\s*"[^"]*PerDay').hasMatch(body) =>
          AiErrorKind.quotaExhausted,
        429
            when !RegExp(r'"quotaId"\s*:\s*"[^"]*PerMinute|"retryDelay"')
                    .hasMatch(body) &&
                _usedUpText.hasMatch(body) =>
          AiErrorKind.quotaExhausted,
        429 => AiErrorKind.rateLimited,
        400 => AiErrorKind.badResponse,
        _ => AiErrorKind.serviceError,
      };

  /// Words of a 429 for used-up credits, billing or quota.
  static final _usedUpText = RegExp(
    r'credits?\b|billing|prepa(?:y|id)|spend(?:ing)? (?:cap|limit)|'
    r'quota (?:is |has been )?(?:exhausted|used up|depleted)|'
    r'exceeded your current quota',
    caseSensitive: false,
  );
}
