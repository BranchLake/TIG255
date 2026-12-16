import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/switching_analyzer.dart';

class FakeProbe implements NetworkProbe {
  FakeProbe(this.online);
  bool online;
  final controller = StreamController<void>.broadcast();

  @override
  Future<bool> isOnline() async => online;

  @override
  Stream<void> get changes => controller.stream;
}

class FakeAnalyzer implements Analyzer {
  FakeAnalyzer({this.available = true, this.error});
  bool available;
  AiException? error;
  final requests = <AskRequest>[];

  @override
  Future<EngineAvailability> availability() async => available
      ? const EngineAvailability.available()
      : const EngineAvailability.unavailable('Nej');

  @override
  Future<AgentAnswer> ask(AskRequest request) async {
    requests.add(request);
    if (error != null) throw error!;
    return const AgentAnswer(
      status: AnswerStatus.nothingFound,
      libraryVersion: 'v1',
      notices: ['Fast text'],
    );
  }
}

const _req = AskRequest(question: 'Fråga?');

void main() {
  late FakeAnalyzer gemini, gemma;
  late FakeProbe probe;
  SwitchingAnalyzer make() =>
      SwitchingAnalyzer(online: gemini, onDevice: gemma, probe: probe);

  setUp(() {
    gemini = FakeAnalyzer();
    gemma = FakeAnalyzer();
    probe = FakeProbe(true);
  });

  test('online picks Gemini, mode online, notice added', () async {
    final s = make();
    final a = await s.ask(_req);
    expect(gemini.requests.single.mode, AnalyzerMode.online);
    expect(gemma.requests, isEmpty);
    expect(s.mode.value, AiMode.online);
    expect(a.notices, ['Fast text', SwitchingAnalyzer.onlineNotice]);
  });

  for (final kind in [
    AiErrorKind.quotaExhausted,
    AiErrorKind.modelUnavailable,
    AiErrorKind.accessDenied,
    AiErrorKind.serviceError,
  ]) {
    test('Gemini $kind falls back to installed Gemma', () async {
      gemini.error = AiException(kind, code: '429');
      final a = await make().ask(_req);
      expect(gemma.requests.single.mode, AnalyzerMode.offline);
      expect(a.notices.last, SwitchingAnalyzer.fellBackToDeviceNotice);
    });
  }

  test('when Gemma fails after Gemini, its own error is shown', () async {
    gemini.error = const AiException(AiErrorKind.quotaExhausted, code: '429');
    gemma.error = const AiException(
      AiErrorKind.replyTooLong,
      code: 'GEMMA-LÄNGD',
    );
    await expectLater(
      make().ask(_req),
      throwsA(
        isA<AiException>()
            .having((e) => e.kind, 'kind', AiErrorKind.replyTooLong)
            .having((e) => e.message, 'message', contains('telefonen'))
            .having((e) => e.message, 'message', endsWith('(kod GEMMA-LÄNGD)')),
      ),
    );
  });

  test('offline, a Gemma failure falls back to Gemini once', () async {
    probe.online = false;
    gemma.error = const AiException(
      AiErrorKind.contextFull,
      code: 'GEMMA-KONTEXT',
    );
    final a = await make().ask(_req);
    expect(gemini.requests, hasLength(1));
    expect(a.notices.last, SwitchingAnalyzer.fellBackToOnlineNotice);
  });

  test('offline, Gemma failing and no network keeps Gemma\'s error', () async {
    probe.online = false;
    gemma.error = const AiException(
      AiErrorKind.contextFull,
      code: 'GEMMA-KONTEXT',
    );
    gemini.error = const AiException(AiErrorKind.noConnection);
    await expectLater(
      make().ask(_req),
      throwsA(
        isA<AiException>().having(
          (e) => e.kind,
          'kind',
          AiErrorKind.contextFull,
        ),
      ),
    );
  });

  test('Gemini quota without Gemma installed says the quota is out', () async {
    gemma.available = false;
    gemini.error = const AiException(AiErrorKind.quotaExhausted, code: '429');
    await expectLater(
      make().ask(_req),
      throwsA(
        isA<AiException>().having(
          (e) => e.message,
          'message',
          startsWith('Dagens gratiskvot'),
        ),
      ),
    );
  });

  test('Idéläge and own thoughts pass through the switch', () async {
    gemini = _Answering();
    final s = make();
    final a = await s.ask(const AskRequest(question: 'Fråga?', ideaMode: true));
    expect((gemini as _Answering).requests.single.ideaMode, isTrue);
    expect(a.ownThoughts, ['Tanke.']);
    expect(a.ideas, ['Idé.']);
    expect(a.notices.last, SwitchingAnalyzer.onlineNotice);
  });

  test('offline picks Gemma with offline caps and Swedish notice', () async {
    probe.online = false;
    final s = make();
    final a = await s.ask(_req);
    expect(gemma.requests.single.mode, AnalyzerMode.offline);
    expect(gemini.requests, isEmpty);
    expect(s.mode.value, AiMode.onDevice);
    expect(a.notices.last, 'Svar från AI på telefonen (offline)');
    expect(a.libraryVersion, 'v1');
  });

  test('network error falls back once to the other engine', () async {
    gemini.error = const AiException(AiErrorKind.noConnection);
    final s = make();
    final a = await s.ask(_req);
    expect(gemini.requests, hasLength(1));
    expect(gemma.requests, hasLength(1));
    expect(gemma.requests.single.mode, AnalyzerMode.offline);
    expect(a.notices.last, SwitchingAnalyzer.fellBackToDeviceNotice);
    expect(s.mode.value, AiMode.onDevice);
  });

  test('fallback happens only once; the second error is thrown', () async {
    gemini.error = const AiException(AiErrorKind.timeout);
    gemma.error = const AiException(AiErrorKind.serviceError);
    await expectLater(
      make().ask(_req),
      throwsA(
        isA<AiException>().having(
          (e) => e.kind,
          'kind',
          AiErrorKind.serviceError,
        ),
      ),
    );
    expect(gemini.requests, hasLength(1));
    expect(gemma.requests, hasLength(1));
  });

  test('non-network errors do not fall back', () async {
    gemini.error = const AiException(AiErrorKind.blocked);
    await expectLater(make().ask(_req), throwsA(isA<AiException>()));
    expect(gemma.requests, isEmpty);
  });

  test('unavailable engine is skipped', () async {
    gemini.available = false;
    final s = make();
    await s.ask(_req);
    expect(gemma.requests, hasLength(1));
    expect(s.mode.value, AiMode.onDevice);
  });

  test('both unavailable gives Swedish AiException and mode none', () async {
    gemini.available = false;
    gemma.available = false;
    final s = make();
    await expectLater(
      s.ask(_req),
      throwsA(
        isA<AiException>().having((e) => e.message, 'message', isNotEmpty),
      ),
    );
    expect(s.mode.value, AiMode.none);
    final av = await s.availability();
    expect(av.isAvailable, isFalse);
    expect(av.reason, SwitchingAnalyzer.noAiText);
    expect(AiMode.none.label, 'Ingen AI');
  });

  test('mode follows network changes; preference forces an engine', () async {
    final s = make();
    await s.start();
    expect(s.mode.value, AiMode.online);
    probe.online = false;
    probe.controller.add(null);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(s.mode.value, AiMode.onDevice);
    s.preference.value = AiModePreference.onlineOnly;
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(s.mode.value, AiMode.online);
    gemini.error = const AiException(AiErrorKind.noConnection);
    await expectLater(s.ask(_req), throwsA(isA<AiException>()));
    expect(gemma.requests, isEmpty);
    s.dispose();
  });
}

class _Answering extends FakeAnalyzer {
  @override
  Future<AgentAnswer> ask(AskRequest request) async {
    requests.add(request);
    return const AgentAnswer(
      status: AnswerStatus.nothingFound,
      libraryVersion: 'v1',
      ownThoughts: ['Tanke.'],
      ideas: ['Idé.'],
    );
  }
}
