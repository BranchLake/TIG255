import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/ai/ai_mode_settings.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/online_ai.dart';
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

  test(
    'a used-up daily quota falls back to Gemma with the quota notice',
    () async {
      gemini.error = const AiException(AiErrorKind.quotaExhausted, code: '429');
      final s = make();
      final a = await s.ask(_req);
      expect(gemma.requests.single.mode, AnalyzerMode.offline);
      expect(a.notices.last, SwitchingAnalyzer.quotaToDeviceNotice);
      expect(s.mode.value, AiMode.onDevice);
    },
  );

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

  // Online-AI needs the internet (README §5), so offline there is nothing
  // to fall back to: Gemma's own error is shown.
  test(
    'offline, a Gemma failure shows its own error, Gemini untried',
    () async {
      probe.online = false;
      gemma.error = const AiException(
        AiErrorKind.contextFull,
        code: 'GEMMA-KONTEXT',
      );
      await expectLater(
        make().ask(_req),
        throwsA(
          isA<AiException>()
              .having((e) => e.kind, 'kind', AiErrorKind.contextFull)
              .having(
                (e) => e.message,
                'message',
                endsWith('(kod GEMMA-KONTEXT)'),
              ),
        ),
      );
      expect(gemini.requests, isEmpty);
    },
  );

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
    // Online-AI forced while offline: nothing can answer.
    s.preference.value = AiModePreference.onlineOnly;
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(s.mode.value, AiMode.none);
    final av = await s.availability();
    expect(av.reason, SwitchingAnalyzer.onlineOfflineText);
    probe.online = true;
    probe.controller.add(null);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(s.mode.value, AiMode.online);
    gemini.error = const AiException(AiErrorKind.noConnection);
    await expectLater(s.ask(_req), throwsA(isA<AiException>()));
    expect(gemma.requests, isEmpty);
    s.dispose();
  });

  test('forced Ingen AI: mode none, no engine called, AI-off notice', () async {
    final s = make();
    await s.start();
    expect(s.mode.value, AiMode.online);
    await s.select(AiModePreference.none);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(s.mode.value, AiMode.none);
    expect(s.current, isNull);
    final av = await s.availability();
    expect(av.isAvailable, isFalse);
    expect(av.reason, SwitchingAnalyzer.aiOffText);
    await expectLater(s.ask(_req), throwsA(isA<AiException>()));
    expect(gemini.requests, isEmpty);
    expect(gemma.requests, isEmpty);
    expect(s.mode.value, AiMode.none);
    s.dispose();
  });

  test('preference is shared with and saved by the settings', () async {
    final store = MemoryAiModeStore('onDeviceOnly');
    final settings = AiModeSettings(store: store);
    await settings.load();
    final s = SwitchingAnalyzer(
      online: gemini,
      onDevice: gemma,
      probe: probe,
      settings: settings,
    );
    await s.refresh();
    expect(s.mode.value, AiMode.onDevice);
    await s.select(AiModePreference.onlineOnly);
    expect(store.saved, 'onlineOnly');
    expect(settings.preference.value, AiModePreference.onlineOnly);
    s.dispose();
    // The shared settings outlive the analyzer.
    expect(settings.preference.value, AiModePreference.onlineOnly);
  });

  test(
    'saved forced mode that is unavailable: kept, chip shows none',
    () async {
      gemma.available = false;
      final settings = AiModeSettings(store: MemoryAiModeStore('onDeviceOnly'));
      await settings.load();
      final s = SwitchingAnalyzer(
        online: gemini,
        onDevice: gemma,
        probe: probe,
        settings: settings,
      );
      await s.refresh();
      expect(s.mode.value, AiMode.none);
      expect(s.preference.value, AiModePreference.onDeviceOnly);
    },
  );

  test('blockers: no internet, no key, model missing', () async {
    final s = make();
    expect(await s.blockers(), (online: null, onDevice: null));
    probe.online = false;
    expect((await s.blockers()).online, SwitchingAnalyzer.noInternetReason);
    gemini.available = false;
    gemma.available = false;
    final b = await s.blockers();
    expect(b.online, SwitchingAnalyzer.noKeyReason);
    expect(b.onDevice, 'Nej');
  });

  test('no-key reason is the one shared text', () {
    expect(
      SwitchingAnalyzer.noKeyReason,
      'Saknar nyckel i den här versionen av appen.',
    );
    expect(SwitchingAnalyzer.noKeyReason, OnlineAiSettings.noKeyReason);
  });

  test('blockers: saved service lost its key, another has one', () async {
    final keys = OnlineAiSettings(
      store: _NoStore(),
      hasGemini: false,
      hasGroq: true,
    )..choice.value = OnlineAiChoice.gemini;
    gemini.available = false; // the routing engine has nothing for Gemini
    final s = SwitchingAnalyzer(
      online: gemini,
      onDevice: gemma,
      probe: probe,
      onlineSettingsOverride: keys,
    );
    expect(
      (await s.blockers()).online,
      'Den valda online-tjänsten (Gemini) saknar nyckel. '
      'Byt under Mer, Online-tjänst.',
    );
    expect(
      keys.choice.value,
      OnlineAiChoice.gemini,
      reason: 'the saved choice is not changed silently',
    );

    // No service has a key at all: the plain no-key text.
    final none = SwitchingAnalyzer(
      online: gemini,
      onDevice: gemma,
      probe: probe,
      onlineSettingsOverride: OnlineAiSettings(
        store: _NoStore(),
        hasGemini: false,
        hasGroq: false,
      )..choice.value = OnlineAiChoice.gemini,
    );
    expect((await none.blockers()).online, SwitchingAnalyzer.noKeyReason);
  });

  test('Automatiskt offline with a key but no model: mode none', () async {
    probe.online = false;
    gemma.available = false;
    final s = make();
    await s.refresh();
    expect(s.mode.value, AiMode.none);
    await expectLater(s.ask(_req), throwsA(isA<AiException>()));
    expect(gemini.requests, isEmpty);
  });

  test('errors without an engine name the real reason', () async {
    final s = make();
    await s.select(AiModePreference.none);
    await expectLater(
      s.ask(_req),
      throwsA(
        isA<AiException>().having(
          (e) => e.message,
          'message',
          SwitchingAnalyzer.aiOffText,
        ),
      ),
    );
    probe.online = false;
    await s.select(AiModePreference.onlineOnly);
    await expectLater(
      s.ask(_req),
      throwsA(
        isA<AiException>().having(
          (e) => e.message,
          'message',
          SwitchingAnalyzer.onlineOfflineText,
        ),
      ),
    );
    gemma.available = false;
    await s.select(AiModePreference.onDeviceOnly);
    await expectLater(
      s.ask(_req),
      throwsA(isA<AiException>().having((e) => e.message, 'message', 'Nej')),
    );
  });

  test('an engine whose availability throws counts as unavailable', () async {
    final s = SwitchingAnalyzer(
      online: _Throwing(),
      onDevice: gemma,
      probe: probe,
    );
    await s.refresh();
    expect(s.mode.value, AiMode.onDevice);
  });
}

class _Throwing extends FakeAnalyzer {
  @override
  Future<EngineAvailability> availability() async => throw StateError('x');
}

class _NoStore implements OnlineAiStore {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String choice) async {}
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
