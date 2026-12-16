// Pins the fallback rules of SwitchingAnalyzer with the exact Swedish
// notices, so removing a notice constant cannot change behaviour unnoticed.
import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/switching_analyzer.dart';

class _Probe implements NetworkProbe {
  _Probe(this.online);
  bool online;

  @override
  Future<bool> isOnline() async => online;

  @override
  Stream<void> get changes => const Stream.empty();
}

class _Engine implements Analyzer {
  AiException? error;
  final requests = <AskRequest>[];

  @override
  Future<EngineAvailability> availability() async =>
      const EngineAvailability.available();

  @override
  Future<AgentAnswer> ask(AskRequest request) async {
    requests.add(request);
    if (error != null) throw error!;
    return const AgentAnswer(
      status: AnswerStatus.nothingFound,
      libraryVersion: 'v1',
    );
  }
}

const _req = AskRequest(question: 'Hur tätar jag dörren?');
const _onlineText = 'Svar från online-AI';
const _deviceText = 'Svar från AI på telefonen (offline)';
const _fellBackText =
    'Svar från AI på telefonen (offline). Online-AI kunde inte nås.';

const _networkKinds = [
  AiErrorKind.noConnection,
  AiErrorKind.timeout,
  AiErrorKind.serviceError,
  AiErrorKind.rateLimited,
];

void main() {
  late _Engine gemini, gemma;
  late _Probe probe;

  SwitchingAnalyzer make() =>
      SwitchingAnalyzer(online: gemini, onDevice: gemma, probe: probe);

  setUp(() {
    gemini = _Engine();
    gemma = _Engine();
    probe = _Probe(true);
  });

  test('notice constants have the exact Swedish texts', () {
    expect(SwitchingAnalyzer.onlineNotice, _onlineText);
    expect(SwitchingAnalyzer.onDeviceNotice, _deviceText);
    expect(SwitchingAnalyzer.fellBackToDeviceNotice, _fellBackText);
  });

  test('normal answers carry exactly one notice', () async {
    expect((await make().ask(_req)).notices, [_onlineText]);
    probe.online = false;
    expect((await make().ask(_req)).notices, [_deviceText]);
  });

  for (final kind in _networkKinds) {
    test('Automatiskt online: $kind falls back once to the phone', () async {
      gemini.error = AiException(kind);
      final s = make();
      final a = await s.ask(_req);
      expect(gemini.requests, hasLength(1));
      expect(gemma.requests, hasLength(1));
      expect(gemma.requests.single.mode, AnalyzerMode.offline);
      expect(a.notices, [_fellBackText]);
      expect(a.notices, isNot(contains(_deviceText)));
      expect(s.mode.value, AiMode.onDevice);
    });
  }

  test('Online-AI forced: a network error never falls back', () async {
    gemini.error = const AiException(AiErrorKind.timeout);
    final s = make();
    await s.select(AiModePreference.onlineOnly);
    await expectLater(s.ask(_req), throwsA(isA<AiException>()));
    expect(gemini.requests, hasLength(1));
    expect(gemma.requests, isEmpty);
  });

  test('AI på telefonen forced: a network-like error never tries online',
      () async {
    gemma.error = const AiException(AiErrorKind.serviceError);
    final s = make();
    await s.select(AiModePreference.onDeviceOnly);
    await expectLater(
      s.ask(_req),
      throwsA(isA<AiException>()
          .having((e) => e.kind, 'kind', AiErrorKind.serviceError)),
    );
    expect(gemma.requests, hasLength(1));
    expect(gemini.requests, isEmpty);
  });

  test('AI på telefonen forced while online answers with the phone notice',
      () async {
    final s = make();
    await s.select(AiModePreference.onDeviceOnly);
    final a = await s.ask(_req);
    expect(gemini.requests, isEmpty);
    expect(a.notices, [_deviceText]);
  });

  test('Automatiskt offline only tries the phone, even when it fails',
      () async {
    probe.online = false;
    gemma.error = const AiException(AiErrorKind.noConnection);
    final s = make();
    await expectLater(s.ask(_req), throwsA(isA<AiException>()));
    expect(gemma.requests, hasLength(1));
    expect(gemini.requests, isEmpty);
  });

  test('the removed online fallback notice is never produced', () async {
    // Every path that answers: online, offline, forced phone, fallback.
    final answers = <AgentAnswer>[];
    answers.add(await make().ask(_req));
    gemini.error = const AiException(AiErrorKind.rateLimited);
    answers.add(await make().ask(_req));
    probe.online = false;
    answers.add(await make().ask(_req));
    for (final a in answers) {
      for (final n in a.notices) {
        expect(n, isNot(contains('AI på telefonen kunde inte svara')));
      }
    }
  });
}
