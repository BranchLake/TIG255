import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/agent/answer_schema.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/groq/groq_config.dart';
import 'package:shelter/ai/groq/groq_engine.dart';
import 'package:shelter/diagnostics/diag_log.dart';

import '../agent/fakes.dart';

/// A local stand-in for Groq's chat completions API. No real network.
class FakeGroq {
  late HttpServer _server;
  final requests = <({String path, String? auth, Map<String, Object?> body})>[];
  final replies = <(int, Object, {String? retryAfter})>[];
  Duration delay = Duration.zero;

  Uri get base => Uri.parse('http://127.0.0.1:${_server.port}/openai/v1/');

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server.listen((req) async {
      final body = await utf8.decoder.bind(req).join();
      requests.add((
        path: req.uri.path,
        auth: req.headers.value(HttpHeaders.authorizationHeader),
        body: (jsonDecode(body) as Map).cast<String, Object?>(),
      ));
      if (delay > Duration.zero) await Future<void>.delayed(delay);
      final (status, reply, :retryAfter) = replies.isEmpty
          ? (200, text('ok'), retryAfter: null)
          : replies.removeAt(0);
      req.response
        ..statusCode = status
        ..headers.contentType = ContentType.json;
      if (retryAfter != null) {
        req.response.headers.set('retry-after', retryAfter);
      }
      req.response.write(reply is String ? reply : jsonEncode(reply));
      await req.response.close();
    });
  }

  Future<void> stop() => _server.close(force: true);

  GroqEngine engine({String key = 'test-key', Duration? timeout}) => GroqEngine(
    apiKey: key,
    baseUri: base,
    snabbTimeout: timeout ?? const Duration(seconds: 5),
    grundligTimeout: timeout ?? const Duration(seconds: 5),
    serviceRetryDelay: Duration.zero,
  );

  static Map<String, Object?> message(
    Map<String, Object?> message, {
    String finishReason = 'stop',
  }) => {
    'choices': [
      {'index': 0, 'message': message, 'finish_reason': finishReason},
    ],
  };

  static Map<String, Object?> text(String t) =>
      message({'role': 'assistant', 'content': t});

  static Map<String, Object?> toolCall(
    String id,
    String name,
    Map<String, Object?> args,
  ) => message({
    'role': 'assistant',
    'content': null,
    'reasoning': 'Jag behöver söka.',
    'tool_calls': [
      {
        'id': id,
        'type': 'function',
        'function': {'name': name, 'arguments': jsonEncode(args)},
      },
    ],
  }, finishReason: 'tool_calls');
}

void main() {
  late FakeGroq server;
  setUp(() async {
    server = FakeGroq();
    await server.start();
  });
  tearDown(() => server.stop());

  EngineConversation conversation({List<AskPhoto> photos = const []}) =>
      EngineConversation(
        system: 'Systemprompt',
        messages: [UserMessage('Fråga', photos: photos)],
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

  Future<ModelMessage> turn(
    GroqEngine engine, {
    EngineConversation? conv,
    List<ToolSpec> tools = const [tool],
  }) => engine.toolTurn(
    conv ?? conversation(),
    tools: tools,
    thinking: ThinkingLevel.snabb,
  );

  test('config: model and endpoint', () {
    expect(GroqConfig.model, 'openai/gpt-oss-120b');
    expect(
      GroqConfig.baseUri.resolve('chat/completions').toString(),
      'https://api.groq.com/openai/v1/chat/completions',
    );
  });

  test('tool turn request shape', () async {
    await turn(server.engine());
    final r = server.requests.single;
    expect(r.path, '/openai/v1/chat/completions');
    expect(r.auth, 'Bearer test-key');
    expect(r.body['model'], 'openai/gpt-oss-120b');
    expect(r.body['messages'], [
      {'role': 'system', 'content': 'Systemprompt'},
      {'role': 'user', 'content': 'Fråga'},
    ]);
    expect(r.body['tools'], [
      {
        'type': 'function',
        'function': {
          'name': 'search_library',
          'description': 'Söker',
          'parameters': tool.parameters,
        },
      },
    ]);
    expect(r.body['tool_choice'], 'auto');
    expect(r.body['reasoning_effort'], 'low');
    expect(r.body.containsKey('response_format'), isFalse);
  });

  test('JSON turn: json_schema, no tools, high reasoning', () async {
    server.replies.add((
      200,
      FakeGroq.text('{"status":"off_topic"}'),
      retryAfter: null,
    ));
    final json = await server.engine().jsonTurn(
      conversation(),
      schema: {'type': 'object'},
      thinking: ThinkingLevel.grundlig,
    );
    expect(json, '{"status":"off_topic"}');
    final body = server.requests.single.body;
    expect(body.containsKey('tools'), isFalse);
    expect(body['reasoning_effort'], 'high');
    expect(body['response_format'], {
      'type': 'json_schema',
      'json_schema': {
        'name': 'answer',
        'strict': false,
        'schema': {'type': 'object'},
      },
    });
  });

  test(
    'tool call round trip: arguments parsed, results sent as role tool',
    () async {
      server.replies
        ..add((
          200,
          FakeGroq.toolCall('call_1', 'search_library', {
            'query': 'vattenkärl',
          }),
          retryAfter: null,
        ))
        ..add((200, FakeGroq.text('Klart.'), retryAfter: null));
      final engine = server.engine();
      final conv = conversation();

      final reply = await turn(engine, conv: conv);
      expect(reply.text, isEmpty);
      final call = reply.toolCalls.single;
      expect((call.id, call.name), ('call_1', 'search_library'));
      expect(call.args, {'query': 'vattenkärl'});

      conv.messages
        ..add(reply)
        ..add(
          ToolResultsMessage([
            ToolResult(callId: call.id, name: call.name, response: {'n': 0}),
          ]),
        );
      expect((await turn(engine, conv: conv)).text, 'Klart.');

      final messages = server.requests[1].body['messages'] as List;
      final assistant = messages[2] as Map;
      expect(assistant['role'], 'assistant');
      expect(
        assistant.containsKey('reasoning'),
        isFalse,
        reason: 'the reasoning is not sent back',
      );
      expect(((assistant['tool_calls'] as List).single as Map)['id'], 'call_1');
      expect(messages[3], {
        'role': 'tool',
        'tool_call_id': 'call_1',
        'content': '{"n":0}',
      });
    },
  );

  test('unparseable tool arguments become an empty map', () async {
    server.replies.add((
      200,
      FakeGroq.message({
        'role': 'assistant',
        'tool_calls': [
          {
            'id': 'c',
            'type': 'function',
            'function': {'name': 'search_library', 'arguments': '{inte json'},
          },
        ],
      }),
      retryAfter: null,
    ));
    expect((await turn(server.engine())).toolCalls.single.args, isEmpty);
  });

  test('a photo is refused before anything is sent', () async {
    final conv = conversation(
      photos: [
        AskPhoto(bytes: Uint8List.fromList([1, 2, 3])),
      ],
    );
    await expectLater(
      turn(server.engine(), conv: conv),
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

  group('errors are Swedish AiExceptions', () {
    Future<AiException> failure(GroqEngine engine) async {
      try {
        await turn(engine);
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
      // Over the per-minute token limit: the next engine takes the step.
      (413, AiErrorKind.rateLimited),
      (422, AiErrorKind.badResponse),
      (429, AiErrorKind.rateLimited),
      (498, AiErrorKind.serviceError),
      (500, AiErrorKind.serviceError),
      (503, AiErrorKind.serviceError),
    ]) {
      test('HTTP $status → $kind', () async {
        final body = {
          'error': {'message': 'x', 'type': 'invalid_request_error'},
        };
        server.replies
          ..add((status, body, retryAfter: null))
          ..add((status, body, retryAfter: null));
        final e = await failure(server.engine());
        expect(e.kind, kind);
        expect(e.code, '$status');
        expect(e.message, endsWith('(kod $status)'));
        expect(e.message, isNot(contains('HTTP')));
      });
    }

    test(
      'HTTP 429 for a per-day limit is the daily quota, not retried',
      () async {
        server.replies.add((
          429,
          {
            'error': {
              'message':
                  'Rate limit reached for model `openai/gpt-oss-120b` on '
                  'tokens per day (TPD): Limit 200000, Used 199990.',
              'type': 'tokens',
              'code': 'rate_limit_exceeded',
            },
          },
          retryAfter: '1',
        ));
        final e = await failure(server.engine());
        expect(e.kind, AiErrorKind.quotaExhausted);
        expect(e.message, startsWith('Dagens gratiskvot'));
        expect(e.message, endsWith('(kod 429)'));
        expect(server.requests, hasLength(1));
      },
    );

    test('HTTP errors go to the diagnostic log without the key', () async {
      final dir = Directory.systemTemp.createTempSync('groq_diag');
      final previous = DiagLog.instance;
      DiagLog.instance = DiagLog(directory: () async => dir, mirror: false);
      addTearDown(() {
        DiagLog.instance = previous;
        dir.deleteSync(recursive: true);
      });
      await DiagLog.instance.init();
      server.replies.add((401, '{}', retryAfter: null));
      await failure(server.engine(key: 'gsk_hemligNyckel0123456789'));
      final lines = DiagLog.instance.readLines();
      expect(lines, contains('HTTP 401 accessDenied'));
      expect(lines, isNot(contains('hemligNyckel')));
    });

    test('HTTP 503 once is retried', () async {
      server.replies
        ..add((503, '{}', retryAfter: null))
        ..add((200, FakeGroq.text('Andra försöket.'), retryAfter: null));
      expect((await turn(server.engine())).text, 'Andra försöket.');
      expect(server.requests, hasLength(2));
    });

    test('HTTP 429 with a short retry-after is retried once', () async {
      server.replies
        ..add((429, '{}', retryAfter: '0'))
        ..add((200, FakeGroq.text('Efter väntan.'), retryAfter: null));
      expect((await turn(server.engine())).text, 'Efter väntan.');
      expect(server.requests, hasLength(2));
    });

    test('HTTP 429 with a long retry-after is not retried', () async {
      server.replies.add((429, '{}', retryAfter: '60'));
      expect((await failure(server.engine())).kind, AiErrorKind.rateLimited);
      expect(server.requests, hasLength(1));
      expect(GroqEngine.retryAfter('7'), const Duration(seconds: 7));
      expect(GroqEngine.retryAfter('nonsens'), isNull);
    });

    test('HTTP 429 with a wait far over the retry limit is the quota, '
        'with the wait as cause', () async {
      server.replies.add((429, '{}', retryAfter: '3600'));
      final e = await failure(server.engine());
      expect(e.kind, AiErrorKind.quotaExhausted);
      expect(e.cause, const Duration(hours: 1));
      expect(server.requests, hasLength(1));
    });

    test('HTTP 413 "Request too large" (TPM) is not retried', () async {
      server.replies.add((
        413,
        {
          'error': {
            'message':
                'Request too large for model `openai/gpt-oss-120b` in '
                'organization `org_x` service tier `on_demand` on tokens per '
                'minute (TPM): Limit 8000, Requested 9500, please reduce your '
                'message size and try again.',
            'type': 'tokens',
            'code': 'rate_limit_exceeded',
          },
        },
        retryAfter: null,
      ));
      final e = await failure(server.engine());
      expect(e.kind, AiErrorKind.rateLimited);
      expect(e.cause, isNot(isA<Duration>()));
      expect(server.requests, hasLength(1));
    });

    test('waitFor reads retry-after or "try again in" in the body', () {
      expect(GroqEngine.waitFor('', '90'), const Duration(seconds: 90));
      expect(
        GroqEngine.waitFor('Please try again in 1m30s. Need more tokens?'),
        const Duration(seconds: 90),
      );
      expect(
        GroqEngine.waitFor('Please try again in 2h3m4.5s.'),
        const Duration(hours: 2, minutes: 3, seconds: 4, milliseconds: 500),
      );
      expect(
        GroqEngine.waitFor('Please try again in 452ms.'),
        const Duration(milliseconds: 452),
      );
      expect(GroqEngine.waitFor('{}'), isNull);
    });

    test('kindFor: per-minute 429 vs used-up 429', () {
      const perMinute =
          'Rate limit reached for model `m` on tokens per minute (TPM): '
          'Limit 8000. Please try again in 7.5s. Need more tokens? Upgrade '
          'at https://console.groq.com/settings/billing';
      expect(GroqEngine.kindFor(429, perMinute), AiErrorKind.rateLimited);
      expect(
        GroqEngine.kindFor(429, 'on requests per day (RPD): Limit 1000'),
        AiErrorKind.quotaExhausted,
      );
      expect(
        GroqEngine.kindFor(429, 'Please try again in 14m2s.'),
        AiErrorKind.quotaExhausted,
      );
      expect(GroqEngine.kindFor(429, '{}', '600'), AiErrorKind.quotaExhausted);
      expect(GroqEngine.kindFor(429, '{}', '20'), AiErrorKind.rateLimited);
    });

    test('a content filter stop is blocked', () async {
      server.replies.add((
        200,
        FakeGroq.message({
          'role': 'assistant',
          'content': '',
        }, finishReason: 'content_filter'),
        retryAfter: null,
      ));
      expect((await failure(server.engine())).kind, AiErrorKind.blocked);
    });

    test('no choices, or an empty message, is a bad response', () async {
      server.replies
        ..add((200, {'choices': []}, retryAfter: null))
        ..add((200, FakeGroq.text('  '), retryAfter: null));
      expect((await failure(server.engine())).kind, AiErrorKind.badResponse);
      expect((await failure(server.engine())).kind, AiErrorKind.badResponse);
    });

    test('a timeout', () async {
      server.delay = const Duration(milliseconds: 500);
      final e = await failure(
        server.engine(timeout: const Duration(milliseconds: 100)),
      );
      expect(e.kind, AiErrorKind.timeout);
    });

    test('no key: not available and nothing sent', () async {
      final engine = server.engine(key: '');
      expect((await engine.availability()).isAvailable, isFalse);
      expect((await failure(engine)).kind, AiErrorKind.notConfigured);
      expect(server.requests, isEmpty);
    });
  });

  test('the agent loop runs end to end over the Groq engine', () async {
    server.replies
      ..add((
        200,
        FakeGroq.toolCall('c1', 'search_library', {'query': 'vattenkärl'}),
        retryAfter: null,
      ))
      ..add((200, FakeGroq.text('Hittade det.'), retryAfter: null))
      ..add((
        200,
        FakeGroq.text(
          answerJson(
            paragraphs: [
              (
                'Vattenkärlen ska fyllas upp.',
                ['MCF0197:iordningstallande:vattenkarl#1'],
              ),
            ],
          ),
        ),
        retryAfter: null,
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
    expect(server.requests, hasLength(3));
  });

  test('Idéläge over Groq: the schema keeps status last, and own thoughts '
      'and ideas come back', () async {
    server.replies
      ..add((
        200,
        FakeGroq.toolCall('c1', 'search_library', {'query': 'vattenkärl'}),
        retryAfter: null,
      ))
      ..add((200, FakeGroq.text('Hittade det.'), retryAfter: null))
      ..add((
        200,
        FakeGroq.text(
          jsonEncode({
            'paragraphs': [
              {
                'text': 'Vattenkärlen ska fyllas upp.',
                'citations': ['MCF0197:iordningstallande:vattenkarl#1'],
              },
            ],
            'own_thoughts': ['Märk kärlen med datum.'],
            'ideas': ['Använd rena dunkar om kärl saknas.'],
            'status': 'answered',
          }),
        ),
        retryAfter: null,
      ));
    final analyzer = AgentAnalyzer(
      engine: server.engine(),
      retriever: FakeRetriever(defaultHits),
      sections: FakeSections(const {}),
      libraryVersion: testVersion,
    );
    final answer = await analyzer.ask(
      const AskRequest(question: 'Hur hanteras vattenkärlen?', ideaMode: true),
    );
    final format =
        (server.requests.last.body['response_format'] as Map)['json_schema']
            as Map;
    final props = ((format['schema'] as Map)['properties'] as Map).keys;
    expect(props, containsAll(['own_thoughts', 'ideas']));
    expect(props.last, 'status');
    expect(
      format['schema'],
      jsonDecode(jsonEncode(answerSchema(ideaMode: true))),
    );
    expect(answer.status, AnswerStatus.answered);
    expect(answer.ownThoughts, ['Märk kärlen med datum.']);
    expect(answer.ideas, ['Använd rena dunkar om kärl saknas.']);
  });
}
