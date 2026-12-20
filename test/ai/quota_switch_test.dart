// Automatic switch to the phone (Gemma) when an online service's daily
// limit is used up: Groq for text, Gemini for photos, only in Automatiskt.
// Fake engines, local fake servers and a fake clock: no network.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/online_ai.dart';
import 'package:shelter/ai/switching_analyzer.dart';
import 'package:shelter/diagnostics/diag_log.dart';
import 'package:shelter/language.dart';

import '../agent/fakes.dart';
import 'gemini_engine_test.dart' show FakeGemini;
import 'groq_engine_test.dart' show FakeGroq;
import 'switching_analyzer_test.dart' show FakeAnalyzer, FakeProbe;

/// Answers every turn (no tool calls, an empty answer), or throws [error].
class _Engine implements ChatEngine {
  _Engine(this.name);
  final String name;
  AiException? error;
  int calls = 0;

  @override
  Future<EngineAvailability> availability() async =>
      const EngineAvailability.available();

  void _call() {
    calls++;
    if (error != null) throw error!;
  }

  @override
  Future<ModelMessage> toolTurn(
    EngineConversation conversation, {
    required List<ToolSpec> tools,
    required ThinkingLevel thinking,
  }) async {
    _call();
    return ModelMessage(text: name);
  }

  @override
  Future<String> jsonTurn(
    EngineConversation conversation, {
    required Map<String, Object?> schema,
    required ThinkingLevel thinking,
  }) async {
    _call();
    return jsonEncode({'status': 'nothing_found', 'paragraphs': []});
  }
}

class _MemStore implements OnlineAiStore {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String choice) async {}
}

class _MemLanguageStore implements LanguageStore {
  String? saved;
  @override
  Future<String?> read() async => saved;
  @override
  Future<void> write(String value) async => saved = value;
}

class _MemQuotaStore implements QuotaStore {
  String? data;
  @override
  Future<String?> read() async => data;
  @override
  Future<void> write(String data) async => this.data = data;
}

const _text = AskRequest(question: 'Hur tätar jag dörren?');
final _photo = AskRequest(
  question: 'Vad ser du på bilden?',
  photos: [AskPhoto(bytes: Uint8List(3))],
);

const _quotaNotice = 'Svar från AI på telefonen. Online-AI:s dagskvot är slut.';

const _groqDaily = (
  429,
  {
    'error': {
      'message':
          'Rate limit reached for model `openai/gpt-oss-120b` in organization '
          '`org_x` service tier `on_demand` on tokens per day (TPD): Limit '
          '200000, Used 199500, Requested 1200. Please try again in 30m0s.',
      'type': 'tokens',
      'code': 'rate_limit_exceeded',
    },
  },
);

const _geminiDaily = (
  429,
  {
    'error': {
      'code': 429,
      'status': 'RESOURCE_EXHAUSTED',
      'details': [
        {
          '@type': 'type.googleapis.com/google.rpc.QuotaFailure',
          'violations': [
            {'quotaId': 'GenerateRequestsPerDayPerProjectPerModel-FreeTier'},
          ],
        },
      ],
    },
  },
);

void main() {
  late DateTime now;
  late QuotaTracker quota;
  late OnlineAiSettings onlineSettings;
  late FakeAnalyzer gemma;
  late FakeProbe probe;

  setUp(() {
    now = DateTime.utc(2026, 12, 20, 12);
    quota = QuotaTracker(now: () => now);
    onlineSettings = OnlineAiSettings(
      store: _MemStore(),
      hasGemini: true,
      hasGroq: true,
    );
    gemma = FakeAnalyzer();
    probe = FakeProbe(true);
  });

  RoutingEngine router({ChatEngine? gemini, ChatEngine? groq}) => RoutingEngine(
    gemini: gemini,
    groq: groq,
    settingsOverride: onlineSettings,
    quota: quota,
  );

  SwitchingAnalyzer switching(ChatEngine engine) => SwitchingAnalyzer(
    online: AgentAnalyzer(
      engine: engine,
      retriever: FakeRetriever(defaultHits),
      sections: FakeSections({}),
      libraryVersion: testVersion,
    ),
    onDevice: gemma,
    probe: probe,
  );

  group('with fake engines', () {
    late _Engine gemini, groq;
    late SwitchingAnalyzer s;

    setUp(() {
      gemini = _Engine('gemini');
      groq = _Engine('groq');
      s = switching(router(gemini: gemini, groq: groq));
    });

    test(
      'text with Groq used up goes to Gemma, Gemini is not called',
      () async {
        groq.error = const AiException(
          AiErrorKind.quotaExhausted,
          cause: Duration(minutes: 30),
          code: '429',
        );
        final a = await s.ask(_text);
        expect(groq.calls, 1);
        expect(gemini.calls, 0);
        expect(gemma.requests.single.mode, AnalyzerMode.offline);
        expect(a.notices.last, _quotaNotice);
        expect(s.mode.value, AiMode.onDevice);
        expect(
          quota.usedUpUntil(OnlineService.groq),
          now.add(const Duration(minutes: 30)),
        );
      },
    );

    test(
      'a photo with Gemini used up goes to Gemma, Groq is not called',
      () async {
        gemini.error = const AiException(
          AiErrorKind.quotaExhausted,
          code: '429',
        );
        final a = await s.ask(_photo);
        expect(gemini.calls, 1);
        expect(groq.calls, 0);
        expect(gemma.requests.single.photos, hasLength(1));
        expect(a.notices.last, _quotaNotice);
        // Gemini resets at the next 08:00 UTC (midnight Pacific Time).
        expect(
          quota.usedUpUntil(OnlineService.gemini),
          DateTime.utc(2026, 12, 21, 8),
        );
        // Text questions still go to Groq.
        final t = await s.ask(_text);
        expect(t.notices.last, SwitchingAnalyzer.onlineNotice);
        expect(groq.calls, greaterThan(0));
      },
    );

    test('later questions skip the used-up service until it resets', () async {
      groq.error = const AiException(
        AiErrorKind.quotaExhausted,
        cause: Duration(minutes: 30),
      );
      await s.ask(_text);
      expect(groq.calls, 1);

      // Still used up: no call to Groq (nor Gemini), the chip shows Gemma.
      groq.error = null;
      await s.refresh();
      expect(s.mode.value, AiMode.onDevice);
      expect(s.mode.value.label, 'AI på telefonen');
      final again = await s.ask(_text);
      expect(again.notices.last, _quotaNotice);
      expect((groq.calls, gemini.calls), (1, 0));
      expect(gemma.requests, hasLength(2));

      // After the reset, Groq is tried again.
      now = now.add(const Duration(minutes: 31));
      await s.refresh();
      expect(s.mode.value, AiMode.online);
      final online = await s.ask(_text);
      expect(online.notices.last, SwitchingAnalyzer.onlineNotice);
      expect(groq.calls, greaterThan(1));
      expect(gemma.requests, hasLength(2));
    });

    test(
      'Gemini used up is skipped for photos until the next 08:00 UTC',
      () async {
        quota.markUsedUp(OnlineService.gemini);
        await s.ask(_photo);
        expect(gemini.calls, 0);
        now = DateTime.utc(2026, 12, 21, 7, 59);
        await s.ask(_photo);
        expect(gemini.calls, 0);
        expect(gemma.requests, hasLength(2));
        now = DateTime.utc(2026, 12, 21, 8, 1);
        final a = await s.ask(_photo);
        expect(gemini.calls, greaterThan(0));
        expect(a.notices.last, SwitchingAnalyzer.onlineNotice);
      },
    );

    test('Online-AI forced with a used-up quota shows the quota message, '
        'Gemma untried', () async {
      await s.select(AiModePreference.onlineOnly);
      groq.error = const AiException(AiErrorKind.quotaExhausted, code: '429');
      Matcher quotaError() => throwsA(
        isA<AiException>()
            .having((e) => e.kind, 'kind', AiErrorKind.quotaExhausted)
            .having(
              (e) => e.message,
              'message',
              startsWith('Dagens gratiskvot'),
            ),
      );
      await expectLater(s.ask(_text), quotaError());
      expect(groq.calls, 1);
      // The second question sends nothing.
      await expectLater(s.ask(_text), quotaError());
      expect((groq.calls, gemini.calls), (1, 0));
      expect(gemma.requests, isEmpty);
      await s.refresh();
      expect(s.mode.value, AiMode.online);
    });

    test('AI på telefonen never calls online', () async {
      await s.select(AiModePreference.onDeviceOnly);
      final a = await s.ask(_text);
      await s.ask(_photo);
      expect((groq.calls, gemini.calls), (0, 0));
      expect(gemma.requests, hasLength(2));
      expect(a.notices.last, SwitchingAnalyzer.onDeviceNotice);
    });

    test('offline never calls online, also with a used-up quota', () async {
      probe.online = false;
      quota.markUsedUp(OnlineService.groq);
      final a = await s.ask(_text);
      await s.ask(_photo);
      expect((groq.calls, gemini.calls), (0, 0));
      expect(a.notices.last, SwitchingAnalyzer.onDeviceNotice);
    });

    test(
      'Gemma not installed: the honest quota message, chip Ingen AI',
      () async {
        gemma.available = false;
        quota.markUsedUp(OnlineService.groq);
        await expectLater(
          s.ask(_text),
          throwsA(
            isA<AiException>()
                .having((e) => e.kind, 'kind', AiErrorKind.quotaExhausted)
                .having(
                  (e) => e.message,
                  'message',
                  startsWith('Dagens gratiskvot'),
                ),
          ),
        );
        expect((groq.calls, gemini.calls), (0, 0));
        expect(s.mode.value, AiMode.none);
      },
    );

    test(
      'Gemma not installed, quota hit during the question: quota message',
      () async {
        gemma.available = false;
        groq.error = const AiException(AiErrorKind.quotaExhausted, code: '429');
        await expectLater(
          s.ask(_text),
          throwsA(
            isA<AiException>().having(
              (e) => e.message,
              'message',
              startsWith('Dagens gratiskvot'),
            ),
          ),
        );
        expect(gemini.calls, 0);
      },
    );

    test('a per-minute limit still tries Gemini, then the phone', () async {
      groq.error = const AiException(AiErrorKind.rateLimited, code: '429');
      final a = await s.ask(_text);
      expect(gemini.calls, greaterThan(0));
      expect(a.notices.last, SwitchingAnalyzer.onlineNotice);
      expect(quota.isUsedUp(OnlineService.groq), isFalse);

      gemini.error = const AiException(AiErrorKind.serviceError, code: '503');
      final b = await s.ask(_text);
      expect(b.notices.last, SwitchingAnalyzer.fellBackToDeviceNotice);
    });

    test('the diagnostic log says why, without user text', () async {
      final dir = Directory.systemTemp.createTempSync('quota_diag');
      final previous = DiagLog.instance;
      DiagLog.instance = DiagLog(directory: () async => dir, mirror: false);
      addTearDown(() {
        DiagLog.instance = previous;
        dir.deleteSync(recursive: true);
      });
      await DiagLog.instance.init();
      groq.error = const AiException(AiErrorKind.quotaExhausted);
      await s.ask(_text);
      await s.ask(_text);
      final lines = DiagLog.instance.readLines();
      expect(
        lines,
        contains('W/Online-AI: Groq: dagskvoten är slut, hoppas över'),
      );
      expect(
        lines,
        contains(
          'W/AI: Online-AI:s dagskvot är slut: AI på telefonen svarar '
          '(bild: nej)',
        ),
      );
      expect(lines, isNot(contains('dörren')));
    });
  });

  test('the quota notice in Swedish and English', () async {
    expect(SwitchingAnalyzer.quotaToDeviceNotice, _quotaNotice);
    LanguageSettings.instance = LanguageSettings(store: _MemLanguageStore());
    addTearDown(() => LanguageSettings.instance = LanguageSettings());
    await LanguageSettings.instance.select(AppLanguage.en);
    expect(
      SwitchingAnalyzer.quotaToDeviceNotice,
      "Answer from AI on the phone. The online AI's daily quota is used up.",
    );
  });

  group('with the real engines over fake servers', () {
    late FakeGemini geminiServer;
    late FakeGroq groqServer;

    setUp(() async {
      geminiServer = FakeGemini();
      groqServer = FakeGroq();
      await geminiServer.start();
      await groqServer.start();
    });

    tearDown(() async {
      await geminiServer.stop();
      await groqServer.stop();
    });

    test(
      'Groq per-day 429 on text: Gemma answers, Gemini gets nothing',
      () async {
        groqServer.replies.add((
          _groqDaily.$1,
          _groqDaily.$2,
          retryAfter: null,
        ));
        final s = switching(
          router(gemini: geminiServer.engine(), groq: groqServer.engine()),
        );
        final a = await s.ask(_text);
        expect(groqServer.requests, hasLength(1));
        expect(geminiServer.requests, isEmpty);
        expect(a.notices.last, _quotaNotice);
        expect(
          quota.usedUpUntil(OnlineService.groq),
          now.add(const Duration(minutes: 30)),
          reason: '"Please try again in 30m0s"',
        );
        await s.ask(_text);
        expect(groqServer.requests, hasLength(1));
      },
    );

    test('Gemini per-day 429 on both models with a photo: Gemma answers, '
        'Groq gets nothing', () async {
      geminiServer.replies
        ..add(_geminiDaily)
        ..add(_geminiDaily);
      final s = switching(
        router(gemini: geminiServer.engine(), groq: groqServer.engine()),
      );
      final a = await s.ask(_photo);
      expect(geminiServer.models, hasLength(2), reason: 'both models tried');
      expect(groqServer.requests, isEmpty);
      expect(a.notices.last, _quotaNotice);
      await s.ask(_photo);
      expect(geminiServer.requests, hasLength(2));
    });

    test('Groq 413 TPM goes to the next engine', () async {
      groqServer.replies.add((
        413,
        {
          'error': {
            'message':
                'Request too large for model `openai/gpt-oss-120b` on tokens '
                'per minute (TPM): Limit 8000, Requested 9500.',
            'type': 'tokens',
          },
        },
        retryAfter: null,
      ));
      final gemini = _Engine('gemini');
      final r = router(gemini: gemini, groq: groqServer.engine());
      final reply = await r.toolTurn(
        EngineConversation(system: 's', messages: [const UserMessage('Fråga')]),
        tools: const [],
        thinking: ThinkingLevel.snabb,
      );
      expect(reply.text, 'gemini');
      expect(groqServer.requests, hasLength(1));
      expect(quota.isUsedUp(OnlineService.groq), isFalse);
    });
  });

  group('QuotaTracker', () {
    test('Groq: the wait, at least a minute, else an hour', () {
      quota.markUsedUp(OnlineService.groq, wait: const Duration(seconds: 5));
      expect(
        quota.usedUpUntil(OnlineService.groq),
        now.add(QuotaTracker.minWait),
      );
      quota.markUsedUp(OnlineService.groq);
      expect(
        quota.usedUpUntil(OnlineService.groq),
        now.add(const Duration(hours: 1)),
      );
    });

    test('Gemini resets at the next 08:00 UTC', () {
      expect(
        QuotaTracker.geminiReset(DateTime.utc(2026, 12, 20, 7, 59)),
        DateTime.utc(2026, 12, 20, 8),
      );
      expect(
        QuotaTracker.geminiReset(DateTime.utc(2026, 12, 20, 8)),
        DateTime.utc(2026, 12, 21, 8),
      );
    });

    test(
      'the state is saved and read back; expired marks are dropped',
      () async {
        final store = _MemQuotaStore();
        QuotaTracker(store: store, now: () => now)
          ..markUsedUp(OnlineService.groq)
          ..markUsedUp(OnlineService.gemini);
        await Future<void>.delayed(Duration.zero);
        expect(store.data, isNotNull);

        final restored = QuotaTracker(store: store, now: () => now);
        await restored.load();
        expect(restored.isUsedUp(OnlineService.groq), isTrue);
        expect(restored.isUsedUp(OnlineService.gemini), isTrue);

        now = now.add(const Duration(hours: 2));
        final later = QuotaTracker(store: store, now: () => now);
        await later.load();
        expect(later.isUsedUp(OnlineService.groq), isFalse);
        expect(later.isUsedUp(OnlineService.gemini), isTrue);
      },
    );

    test('junk in the file means nothing is used up', () async {
      final store = _MemQuotaStore()..data = 'lila';
      final t = QuotaTracker(store: store, now: () => now);
      await t.load();
      expect(t.isUsedUp(OnlineService.groq), isFalse);
    });
  });
}
