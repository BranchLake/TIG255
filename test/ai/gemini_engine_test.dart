import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/gemini/gemini_config.dart';
import 'package:shelter/ai/gemini/gemini_engine.dart';

import '../agent/fakes.dart';

/// A local stand-in for the Gemini REST API. No real network.
class FakeGemini {
  late HttpServer _server;
  final requests = <({String path, String? key, Map<String, Object?> body})>[];
  final replies = <(int, Object)>[];
  Duration delay = Duration.zero;

  /// Delays only requests whose path contains this text (e.g. a model).
  String? slowPath;

  Uri get base => Uri.parse('http://127.0.0.1:${_server.port}/v1beta/');

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server.listen((req) async {
      final body = await utf8.decoder.bind(req).join();
      requests.add((
        path: req.uri.path,
        key: req.headers.value('x-goog-api-key'),
        body: (jsonDecode(body) as Map).cast<String, Object?>(),
      ));
      final slow = slowPath == null || req.uri.path.contains(slowPath!);
      if (delay > Duration.zero && slow) await Future<void>.delayed(delay);
      final (status, reply) = replies.isEmpty
          ? (200, text('ok'))
          : replies.removeAt(0);
      req.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(reply is String ? reply : jsonEncode(reply));
      await req.response.close();
    });
  }

  Future<void> stop() => _server.close(force: true);

  GeminiEngine engine({
    String key = 'test-key',
    Duration? timeout,
    String? fallbackModel = GeminiConfig.fallbackModel,
    DateTime Function()? now,
  }) => GeminiEngine(
    apiKey: key,
    baseUri: base,
    fallbackModel: fallbackModel,
    snabbTimeout: timeout ?? const Duration(seconds: 5),
    grundligTimeout: timeout ?? const Duration(seconds: 5),
    serviceRetryDelay: Duration.zero,
    now: now,
  );

  /// The model of each request, in order.
  List<String> get models => [
    for (final r in requests) r.path.split('/models/').last.split(':').first,
  ];

  static Map<String, Object?> parts(List<Map<String, Object?>> parts) => {
    'candidates': [
      {
        'content': {'role': 'model', 'parts': parts},
        'finishReason': 'STOP',
      },
    ],
  };

  static Map<String, Object?> text(String t) => parts([
    {'text': t},
  ]);
}

void main() {
  late FakeGemini server;
  setUp(() async {
    server = FakeGemini();
    await server.start();
  });
  tearDown(() => server.stop());

  EngineConversation conversation() => EngineConversation(
    system: 'Systemprompt',
    messages: [
      UserMessage(
        'Fråga',
        photos: [
          AskPhoto(bytes: Uint8List.fromList([1, 2, 3]), mimeType: 'image/png'),
        ],
      ),
    ],
  );

  const tool = ToolSpec(
    name: 'search_library',
    description: 'Söker',
    parameters: {
      'type': 'object',
      'properties': {
        'query': {'type': 'string', 'description': 'Sökord'},
      },
      'required': ['query'],
    },
  );

  test('config: model id and default endpoint', () {
    expect(GeminiConfig.model, 'gemini-3.8-flash');
    expect(GeminiConfig.fallbackModel, 'gemini-3.5-flash');
    expect(
      GeminiConfig.baseUri
          .resolve('models/${GeminiConfig.model}:generateContent')
          .toString(),
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash:generateContent',
    );
  });

  test('tool turn request shape', () async {
    await server.engine().toolTurn(
      conversation(),
      tools: [tool],
      thinking: ThinkingLevel.snabb,
    );
    final r = server.requests.single;
    expect(r.path, '/v1beta/models/gemini-3.8-flash:generateContent');
    expect(r.key, 'test-key');
    expect(r.body['systemInstruction'], {
      'parts': [
        {'text': 'Systemprompt'},
      ],
    });
    expect(r.body['contents'], [
      {
        'role': 'user',
        'parts': [
          {'text': 'Fråga'},
          {
            'inlineData': {
              'mimeType': 'image/png',
              'data': base64Encode([1, 2, 3]),
            },
          },
        ],
      },
    ]);
    expect(r.body['tools'], [
      {
        'functionDeclarations': [
          {
            'name': 'search_library',
            'description': 'Söker',
            'parameters': {
              'type': 'OBJECT',
              'properties': {
                'query': {'type': 'STRING', 'description': 'Sökord'},
              },
              'required': ['query'],
            },
          },
        ],
      },
    ]);
    expect(r.body['generationConfig'], {
      'thinkingConfig': {'thinkingLevel': 'LOW'},
    });
  });

  test(
    'JSON turn: responseMimeType, responseJsonSchema, no tools, HIGH',
    () async {
      server.replies.add((200, FakeGemini.text('{"status":"off_topic"}')));
      final json = await server.engine().jsonTurn(
        conversation(),
        schema: {'type': 'object'},
        thinking: ThinkingLevel.grundlig,
      );
      expect(json, '{"status":"off_topic"}');
      final body = server.requests.single.body;
      expect(body.containsKey('tools'), isFalse);
      expect(body['generationConfig'], {
        'thinkingConfig': {'thinkingLevel': 'HIGH'},
        'responseMimeType': 'application/json',
        'responseJsonSchema': {'type': 'object'},
      });
    },
  );

  test(
    'function call round trip echoes the model parts with thought signatures',
    () async {
      final modelParts = [
        {'text': 'tänker…', 'thought': true},
        {
          'functionCall': {
            'id': 'call-1',
            'name': 'search_library',
            'args': {'query': 'vattenkärl'},
          },
          'thoughtSignature': 'c2lnbmF0dXI=',
        },
      ];
      server.replies
        ..add((200, FakeGemini.parts(modelParts)))
        ..add((200, FakeGemini.text('Klart.')));
      final engine = server.engine();
      final conv = conversation();

      final reply = await engine.toolTurn(
        conv,
        tools: [tool],
        thinking: ThinkingLevel.snabb,
      );
      expect(reply.text, isEmpty, reason: 'thought text is not visible text');
      final call = reply.toolCalls.single;
      expect((call.id, call.name), ('call-1', 'search_library'));
      expect(call.args, {'query': 'vattenkärl'});

      conv.messages
        ..add(reply)
        ..add(
          ToolResultsMessage([
            ToolResult(
              callId: call.id,
              name: call.name,
              response: {'passages': []},
            ),
          ]),
        );
      final second = await engine.toolTurn(
        conv,
        tools: [tool],
        thinking: ThinkingLevel.snabb,
      );
      expect(second.text, 'Klart.');
      expect(second.toolCalls, isEmpty);

      final contents = server.requests[1].body['contents'] as List;
      expect(contents[1], {'role': 'model', 'parts': modelParts});
      expect(contents[2], {
        'role': 'user',
        'parts': [
          {
            'functionResponse': {
              'id': 'call-1',
              'name': 'search_library',
              'response': {'passages': []},
            },
          },
        ],
      });
    },
  );

  test('tool calls made by another engine get the placeholder signature', () {
    final body = server.engine().buildRequest(
      EngineConversation(
        system: 's',
        messages: [
          const UserMessage('Fråga'),
          ModelMessage(
            toolCalls: const [
              ToolCall(id: 'call_1', name: 'search_library', args: {'q': 'a'}),
              ToolCall(id: 'call_2', name: 'get_section', args: {'id': 'b'}),
            ],
            raw: const {'role': 'assistant'}, // Groq's form, not Gemini's
          ),
        ],
      ),
      thinking: ThinkingLevel.snabb,
    );
    final parts =
        ((body['contents'] as List)[1] as Map)['parts'] as List<Object?>;
    expect(parts, [
      {
        'functionCall': {
          'id': 'call_1',
          'name': 'search_library',
          'args': {'q': 'a'},
        },
        'thoughtSignature': 'skip_thought_signature_validator',
      },
      {
        'functionCall': {
          'id': 'call_2',
          'name': 'get_section',
          'args': {'id': 'b'},
        },
      },
    ]);
  });

  group('errors are Swedish AiExceptions', () {
    Future<AiException> failure(GeminiEngine engine) async {
      try {
        await engine.toolTurn(
          conversation(),
          tools: const [],
          thinking: ThinkingLevel.snabb,
        );
      } on AiException catch (e) {
        return e;
      }
      fail('no exception');
    }

    for (final (status, kind) in [
      (400, AiErrorKind.badResponse),
      (401, AiErrorKind.accessDenied),
      (403, AiErrorKind.accessDenied),
      (404, AiErrorKind.modelUnavailable),
      (429, AiErrorKind.rateLimited),
      (500, AiErrorKind.serviceError),
      (503, AiErrorKind.serviceError),
    ]) {
      test('HTTP $status → $kind', () async {
        // Enough for every retry and the fallback model.
        for (var i = 0; i < 3; i++) {
          server.replies.add((
            status,
            {
              'error': {'code': status, 'message': 'x'},
            },
          ));
        }
        final e = await failure(server.engine());
        expect(e.kind, kind);
        expect(e.message, isNot(contains('HTTP')));
        expect(e.message, contains('(kod $status'));
      });
    }

    test('429 with a short retryDelay is retried once', () async {
      server.replies
        ..add((
          429,
          {
            'error': {
              'code': 429,
              'details': [
                {'retryDelay': '0.05s'},
              ],
            },
          },
        ))
        ..add((200, FakeGemini.text('Efter väntan.')));
      final reply = await server.engine().toolTurn(
        conversation(),
        tools: const [],
        thinking: ThinkingLevel.snabb,
      );
      expect(reply.text, 'Efter väntan.');
      expect(server.requests, hasLength(2));
    });

    test('429 twice, or with a long retryDelay, is an error', () async {
      final quota = {
        'error': {
          'details': [
            {'retryDelay': '0s'},
          ],
        },
      };
      server.replies
        ..add((429, quota))
        ..add((429, quota));
      expect((await failure(server.engine())).kind, AiErrorKind.rateLimited);
      expect(server.requests, hasLength(2));
      expect(GeminiEngine.retryDelay('{"retryDelay": "45s"}'), isNull);
      expect(
        GeminiEngine.retryDelay('{"retryDelay": "17s"}'),
        const Duration(seconds: 17),
      );
    });

    test('500 on both models says overloaded, with both codes', () async {
      server.replies.addAll([(500, '{}'), (500, '{}'), (500, '{}')]);
      expect(
        (await failure(server.engine())).message,
        'AI-tjänsten är överbelastad eller har ett fel just nu. Försök igen '
        'om en stund. (kod 500, 500)',
      );
    });

    // The real body of an exhausted free daily quota (key-free parts).
    const dailyQuota = (
      429,
      {
        'error': {
          'code': 429,
          'status': 'RESOURCE_EXHAUSTED',
          'details': [
            {
              '@type': 'type.googleapis.com/google.rpc.QuotaFailure',
              'violations': [
                {
                  'quotaId':
                      'GenerateRequestsPerDayPerProjectPerModel-FreeTier',
                  'quotaValue': '20',
                },
              ],
            },
            {
              '@type': 'type.googleapis.com/google.rpc.RetryInfo',
              'retryDelay': '78315s',
            },
          ],
        },
      },
    );

    test('a used-up daily quota tries the fallback model once', () async {
      server.replies
        ..add(dailyQuota)
        ..add((200, FakeGemini.text('Från reservmodellen.')));
      final reply = await server.engine().toolTurn(
        conversation(),
        tools: const [],
        thinking: ThinkingLevel.snabb,
      );
      expect(reply.text, 'Från reservmodellen.');
      expect(server.models, [GeminiConfig.model, GeminiConfig.fallbackModel]);
    });

    test('a used-up daily quota on both models says so', () async {
      server.replies
        ..add(dailyQuota)
        ..add(dailyQuota);
      final e = await failure(server.engine());
      expect(e.kind, AiErrorKind.quotaExhausted);
      expect(
        e.message,
        'Dagens gratiskvot för AI-tjänsten är slut. Försök igen senare eller '
        'använd AI på telefonen. (kod 429, 429)',
      );
      expect(server.requests, hasLength(2));
    });

    test('status mapping', () {
      expect(GeminiEngine.kindFor(404), AiErrorKind.modelUnavailable);
      expect(GeminiEngine.kindFor(429), AiErrorKind.rateLimited);
      expect(GeminiEngine.kindFor(503), AiErrorKind.serviceError);
      expect(GeminiEngine.kindFor(413), AiErrorKind.serviceError);
      expect(
        GeminiEngine.kindFor(
          429,
          '"quotaId": "GenerateRequestsPerDayPerProjectPerModel-FreeTier"',
        ),
        AiErrorKind.quotaExhausted,
      );
      expect(
        GeminiEngine.kindFor(
          429,
          '"quotaId": "GenerateRequestsPerMinutePerProjectPerModel-FreeTier"',
        ),
        AiErrorKind.rateLimited,
      );
    });

    test(
      'used-up credits or billing without a PerDay quotaId is the quota',
      () {
        for (final message in [
          'Your prepayment credits are depleted. Please go to AI Studio to '
              'manage your project and billing.',
          'You exceeded your current quota, please check your plan and '
              'billing details.',
          'Quota exhausted for this project.',
        ]) {
          expect(
            GeminiEngine.kindFor(
              429,
              '{"error": {"code": 429, "message": "$message", '
              '"status": "RESOURCE_EXHAUSTED"}}',
            ),
            AiErrorKind.quotaExhausted,
            reason: message,
          );
        }
      },
    );

    test('a per-minute 429 that mentions billing stays rate limited', () {
      const perMinute =
          '{"error": {"code": 429, "message": "You exceeded your current '
          'quota, please check your plan and billing details. Please retry '
          'in 17.6s.", "status": "RESOURCE_EXHAUSTED", "details": ['
          '{"violations": [{"quotaId": '
          '"GenerateRequestsPerMinutePerProjectPerModel-FreeTier"}]}, '
          '{"retryDelay": "17s"}]}}';
      expect(GeminiEngine.kindFor(429, perMinute), AiErrorKind.rateLimited);
      expect(
        GeminiEngine.kindFor(
          429,
          '{"error": {"message": "Resource has been exhausted (e.g. check '
          'quota).", "status": "RESOURCE_EXHAUSTED"}}',
        ),
        AiErrorKind.rateLimited,
      );
    });

    test('a blocked prompt', () async {
      server.replies.add((
        200,
        {
          'promptFeedback': {'blockReason': 'SAFETY'},
        },
      ));
      expect((await failure(server.engine())).kind, AiErrorKind.blocked);
    });

    test('a candidate stopped for safety without parts', () async {
      server.replies.add((
        200,
        {
          'candidates': [
            {'finishReason': 'SAFETY'},
          ],
        },
      ));
      expect((await failure(server.engine())).kind, AiErrorKind.blocked);
    });

    test('a body that is not JSON', () async {
      server.replies.add((200, 'inte json'));
      expect((await failure(server.engine())).kind, AiErrorKind.badResponse);
    });

    test('no candidates', () async {
      server.replies.add((200, {'candidates': []}));
      expect((await failure(server.engine())).kind, AiErrorKind.badResponse);
    });

    test('a timeout', () async {
      server.delay = const Duration(milliseconds: 500);
      final e = await failure(
        server.engine(timeout: const Duration(milliseconds: 100)),
      );
      expect(e.kind, AiErrorKind.timeout);
      expect(e.message, 'AI-tjänsten svarade inte i tid. Försök igen.');
    });

    test('no connection', () async {
      final base = server.base;
      await server.stop();
      final e = await failure(GeminiEngine(apiKey: 'k', baseUri: base));
      expect(e.kind, AiErrorKind.noConnection);
      expect(e.message, 'Ingen internetanslutning.');
      await server.start(); // for tearDown
    });
  });

  group('an overloaded model', () {
    const primary = GeminiConfig.model;
    const fallback = GeminiConfig.fallbackModel;
    const overloaded = (
      503,
      {
        'error': {'code': 503, 'status': 'UNAVAILABLE'},
      },
    );

    Future<String> ask(GeminiEngine engine) async => (await engine.toolTurn(
      conversation(),
      tools: const [],
      thinking: ThinkingLevel.snabb,
    )).text;

    test('HTTP 503 is retried once on the same model', () async {
      server.replies
        ..add(overloaded)
        ..add((200, FakeGemini.text('Andra försöket.')));
      expect(await ask(server.engine()), 'Andra försöket.');
      expect(server.models, [primary, primary]);
    });

    test('HTTP 503 twice goes to the fallback model', () async {
      server.replies
        ..add(overloaded)
        ..add(overloaded)
        ..add((200, FakeGemini.text('Från reservmodellen.')));
      expect(await ask(server.engine()), 'Från reservmodellen.');
      expect(server.models, [primary, primary, fallback]);
    });

    test('a timeout goes straight to the fallback model', () async {
      server
        ..slowPath = primary
        ..delay = const Duration(milliseconds: 500)
        ..replies.add((200, FakeGemini.text('Från reservmodellen.')));
      final engine = server.engine(timeout: const Duration(milliseconds: 100));
      expect(await ask(engine), 'Från reservmodellen.');
      expect(server.models, [primary, fallback]);
    });

    test(
      'after a failure, calls skip the main model for the cooldown',
      () async {
        var now = DateTime(2026, 12, 15, 12);
        final engine = server.engine(now: () => now);
        server.replies
          ..add(overloaded)
          ..add(overloaded)
          ..add((200, FakeGemini.text('1')))
          ..add((200, FakeGemini.text('2')))
          ..add((200, FakeGemini.text('3')));
        expect(await ask(engine), '1');
        now = now.add(const Duration(minutes: 4));
        expect(await ask(engine), '2');
        now = now.add(const Duration(minutes: 2));
        expect(await ask(engine), '3');
        expect(server.models, [primary, primary, fallback, fallback, primary]);
      },
    );

    test('an HTTP 4xx is not retried and not sent to the fallback', () async {
      server.replies.add((401, '{}'));
      await expectLater(
        ask(server.engine()),
        throwsA(
          isA<AiException>().having(
            (e) => e.kind,
            'kind',
            AiErrorKind.accessDenied,
          ),
        ),
      );
      expect(server.models, [primary]);
    });

    test('without a fallback, 503 and timeouts retry the same model', () async {
      server.replies
        ..add(overloaded)
        ..add((200, FakeGemini.text('Andra försöket.')));
      expect(await ask(server.engine(fallbackModel: null)), 'Andra försöket.');
      expect(server.models, [primary, primary]);

      server
        ..requests.clear()
        ..delay = const Duration(milliseconds: 300);
      final slow = server.engine(
        fallbackModel: null,
        timeout: const Duration(milliseconds: 100),
      );
      await expectLater(
        ask(slow),
        throwsA(
          isA<AiException>().having((e) => e.kind, 'kind', AiErrorKind.timeout),
        ),
      );
      expect(server.models, [primary, primary]);
    });
  });

  group('missing key', () {
    test('reports not available, sends nothing, never crashes', () async {
      final engine = server.engine(key: '');
      final a = await engine.availability();
      expect(a.isAvailable, isFalse);
      expect(
        a.reason,
        'Online-AI är inte tillgänglig i den här versionen av appen.',
      );
      await expectLater(
        engine.toolTurn(
          conversation(),
          tools: const [],
          thinking: ThinkingLevel.snabb,
        ),
        throwsA(
          isA<AiException>().having(
            (e) => e.kind,
            'kind',
            AiErrorKind.notConfigured,
          ),
        ),
      );
      expect(server.requests, isEmpty);
    });

    test('with a key it is available', () async {
      expect((await server.engine().availability()).isAvailable, isTrue);
    });
  });

  test('the agent loop runs end to end over the REST engine', () async {
    server.replies
      ..add((
        200,
        FakeGemini.parts([
          {
            'functionCall': {
              'name': 'search_library',
              'args': {'query': 'vattenkärl'},
            },
            'thoughtSignature': 'sig',
          },
        ]),
      ))
      ..add((200, FakeGemini.text('Hittade det.')))
      ..add((
        200,
        FakeGemini.text(
          answerJson(
            paragraphs: [
              (
                'Vattenkärlen ska fyllas upp.',
                ['MCF0197:iordningstallande:vattenkarl#1'],
              ),
            ],
          ),
        ),
      ));
    final analyzer = AgentAnalyzer(
      engine: server.engine(),
      retriever: FakeRetriever(defaultHits),
      sections: FakeSections(const {}),
      libraryVersion: testVersion,
    );
    final answer = await analyzer.ask(
      const AskRequest(question: 'Hur hanteras vattenkärlen?'),
    );
    expect(answer.paragraphs.single.text, 'Vattenkärlen ska fyllas upp.');
    expect(answer.versionStamp, 'Biblioteksversion 2026.12.0');
    expect(server.requests, hasLength(3));
    final last = server.requests.last.body;
    expect(
      (last['generationConfig'] as Map)['responseMimeType'],
      'application/json',
    );
  });
}
