// Extra checks for the daily-limit switch: a broken quota file never throws,
// and a remembered Gemini limit sends photo questions to the phone at once.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/online_ai.dart';
import 'package:shelter/ai/switching_analyzer.dart';

import '../agent/fakes.dart';
import 'package:shelter/ai/gemini/gemini_engine.dart';
import 'switching_analyzer_test.dart' show FakeAnalyzer, FakeProbe;

class _ThrowingStore implements QuotaStore {
  @override
  Future<String?> read() async => throw const FormatException('unreadable');
  @override
  Future<void> write(String data) async => throw StateError('disk full');
}

class _Mem implements QuotaStore {
  _Mem(this.data);
  String? data;
  @override
  Future<String?> read() async => data;
  @override
  Future<void> write(String d) async => data = d;
}

class _Choice implements OnlineAiStore {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String choice) async {}
}

class _Counting implements ChatEngine {
  int calls = 0;
  @override
  Future<EngineAvailability> availability() async =>
      const EngineAvailability.available();
  @override
  Future<ModelMessage> toolTurn(
    EngineConversation conversation, {
    required List<ToolSpec> tools,
    required ThinkingLevel thinking,
  }) async {
    calls++;
    throw StateError('should not be called');
  }

  @override
  Future<String> jsonTurn(
    EngineConversation conversation, {
    required Map<String, Object?> schema,
    required ThinkingLevel thinking,
  }) async {
    calls++;
    throw StateError('should not be called');
  }
}

void main() {
  final now = DateTime.utc(2026, 12, 20, 12);

  test('a store that throws on read and write never throws', () async {
    final t = QuotaTracker(store: _ThrowingStore(), now: () => now);
    await t.load();
    expect(t.isUsedUp(OnlineService.groq), isFalse);
    t.markUsedUp(OnlineService.groq);
    await Future<void>.delayed(Duration.zero);
    expect(t.isUsedUp(OnlineService.groq), isTrue);
  });

  for (final junk in ['{', '[]', '{"groq": 5}', '{"gemini": "nonsense"}', '']) {
    test('corrupt file "$junk" starts clean', () async {
      final t = QuotaTracker(store: _Mem(junk), now: () => now);
      await t.load();
      expect(t.isUsedUp(OnlineService.groq), isFalse);
      expect(t.isUsedUp(OnlineService.gemini), isFalse);
    });
  }

  test('a past time in the file is ignored', () async {
    final t = QuotaTracker(
      store: _Mem('{"groq":"2026-12-20T11:00:00.000Z"}'),
      now: () => now,
    );
    await t.load();
    expect(t.isUsedUp(OnlineService.groq), isFalse);
  });

  test('Gemini per-minute 429 with billing text is not used up', () {
    const body =
        '{"error":{"code":429,"message":"You exceeded your current quota, '
        'please check your plan and billing details.","details":[{"violations":'
        '[{"quotaId":"GenerateRequestsPerMinutePerProjectPerModel-FreeTier"}]},'
        '{"retryDelay":"20s"}]}}';
    expect(GeminiEngine.kindFor(429, body), AiErrorKind.rateLimited);
    const noQuotaId =
        '{"error":{"message":"check your plan and billing details",'
        '"details":[{"retryDelay":"20s"}]}}';
    expect(GeminiEngine.kindFor(429, noQuotaId), AiErrorKind.rateLimited);
  });

  test('photo with Gemini remembered as used up: Gemma, no engine called', () async {
    final gemini = _Counting(), groq = _Counting();
    final quota = QuotaTracker(now: () => now)..markUsedUp(OnlineService.gemini);
    final gemma = FakeAnalyzer();
    final s = SwitchingAnalyzer(
      online: AgentAnalyzer(
        engine: RoutingEngine(
          gemini: gemini,
          groq: groq,
          quota: quota,
          settingsOverride: OnlineAiSettings(
            store: _Choice(),
            hasGemini: true,
            hasGroq: true,
          ),
        ),
        retriever: FakeRetriever(defaultHits),
        sections: FakeSections({}),
        libraryVersion: testVersion,
      ),
      onDevice: gemma,
      probe: FakeProbe(true),
    );
    final a = await s.ask(
      AskRequest(question: 'Vad är detta?', photos: [AskPhoto(bytes: Uint8List(3))]),
    );
    expect((gemini.calls, groq.calls), (0, 0));
    expect(gemma.requests, hasLength(1));
    expect(a.notices.last, SwitchingAnalyzer.quotaToDeviceNotice);
  });
}
