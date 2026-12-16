import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../agent/agent_analyzer.dart';
import '../diagnostics/diag_log.dart';
import 'analyzer.dart';

/// Which AI answers now. Feeds the AI status chip (README §5).
enum AiMode {
  /// Gemma on the phone.
  onDevice('AI på telefonen'),

  /// Gemini over the network.
  online('Online-AI'),

  /// No engine can answer.
  none('Ingen AI');

  const AiMode(this.label);

  /// The chip text.
  final String label;
}

/// The user's choice in *Mer*.
enum AiModePreference { auto, onlineOnly, onDeviceOnly }

/// Tells whether the internet works. Injectable, so tests don't need a network.
abstract interface class NetworkProbe {
  /// True when the internet is reachable. Never throws.
  Future<bool> isOnline();

  /// Fires when the connection may have changed.
  Stream<void> get changes;
}

/// [NetworkProbe] with `connectivity_plus` (is there a transport?) plus a
/// cheap reachability request, because Wi-Fi behind a captive portal is
/// still "connected".
class ConnectivityNetworkProbe implements NetworkProbe {
  ConnectivityNetworkProbe({
    Connectivity? connectivity,
    Uri? reachabilityUri,
    this.timeout = const Duration(seconds: 3),
  }) : _connectivity = connectivity ?? Connectivity(),
       _uri =
           reachabilityUri ??
           Uri.parse('https://generativelanguage.googleapis.com/');

  final Connectivity _connectivity;
  final Uri _uri;
  final Duration timeout;

  @override
  Stream<void> get changes => _connectivity.onConnectivityChanged;

  @override
  Future<bool> isOnline() async {
    try {
      final transports = await _connectivity.checkConnectivity();
      if (transports.isEmpty ||
          transports.every((t) => t == ConnectivityResult.none)) {
        return false;
      }
      final client = HttpClient()..connectionTimeout = timeout;
      try {
        final request = await client.headUrl(_uri).timeout(timeout);
        final response = await request.close().timeout(timeout);
        await response.drain<void>();
        return true; // Any HTTP answer means the server was reached.
      } finally {
        client.close(force: true);
      }
    } catch (_) {
      return false;
    }
  }
}

/// [Analyzer] that picks Gemini when online and Gemma when offline, and
/// falls back to the other engine once when the chosen one fails with a
/// network error. Each answer carries a notice saying who answered.
class SwitchingAnalyzer implements Analyzer {
  SwitchingAnalyzer({
    required this.online,
    required this.onDevice,
    required this.probe,
  });

  /// Gemini (an `AgentAnalyzer` over `GeminiEngine`).
  /// Without a Gemini key it is simply unavailable.
  final Analyzer online;

  /// Gemma (an `AgentAnalyzer` over `GemmaEngine`).
  final Analyzer onDevice;
  final NetworkProbe probe;

  static const onDeviceNotice = 'Svar från AI på telefonen (offline)';
  static const onlineNotice = 'Svar från online-AI';
  static const fellBackToDeviceNotice =
      'Svar från AI på telefonen (offline). Online-AI kunde inte nås.';
  static const fellBackToOnlineNotice =
      'Svar från online-AI. AI på telefonen kunde inte svara.';
  static const noAiText =
      'Ingen AI är tillgänglig just nu. Guiden fungerar ändå.';

  final _mode = ValueNotifier<AiMode>(AiMode.none);
  final preference = ValueNotifier<AiModePreference>(AiModePreference.auto);
  StreamSubscription<void>? _sub;

  /// The engine that would answer now. Updated by [refresh] and by [ask].
  ValueListenable<AiMode> get mode => _mode;

  /// The [AgentAnalyzer] for the current [mode], or null when there is
  /// none (no engine, or the engine is not an [AgentAnalyzer]).
  AgentAnalyzer? get current {
    final a = switch (_mode.value) {
      AiMode.online => online,
      AiMode.onDevice => onDevice,
      AiMode.none => null,
    };
    return a is AgentAnalyzer ? a : null;
  }

  /// Starts listening for connection changes and checks once.
  Future<void> start() {
    _sub ??= probe.changes.listen((_) => refresh());
    preference.addListener(refresh);
    return refresh();
  }

  void dispose() {
    _sub?.cancel();
    preference.removeListener(refresh);
    _mode.dispose();
    preference.dispose();
  }

  Future<List<_Candidate>> _candidates() async {
    final isOnline = await probe.isOnline().catchError((_) => false);
    final online = _Candidate(AiMode.online, this.online);
    final device = _Candidate(AiMode.onDevice, onDevice);
    final order = switch (preference.value) {
      AiModePreference.onlineOnly => [online],
      AiModePreference.onDeviceOnly => [device],
      AiModePreference.auto => isOnline ? [online, device] : [device, online],
    };
    final usable = <_Candidate>[];
    for (final c in order) {
      final a = await c.analyzer.availability();
      if (a.isAvailable) usable.add(c);
    }
    return usable;
  }

  /// Checks the network and the engines and updates [mode].
  Future<void> refresh() async {
    final usable = await _candidates();
    _mode.value = usable.isEmpty ? AiMode.none : usable.first.mode;
  }

  @override
  Future<EngineAvailability> availability() async {
    await refresh();
    return _mode.value == AiMode.none
        ? const EngineAvailability.unavailable(noAiText)
        : const EngineAvailability.available();
  }

  static bool _isNetworkError(AiException e) => switch (e.kind) {
    AiErrorKind.noConnection ||
    AiErrorKind.timeout ||
    AiErrorKind.serviceError ||
    AiErrorKind.rateLimited ||
    AiErrorKind.quotaExhausted ||
    AiErrorKind.modelUnavailable ||
    AiErrorKind.accessDenied ||
    // The phone's model failed: the online one may still answer.
    AiErrorKind.contextFull ||
    AiErrorKind.replyTooLong ||
    AiErrorKind.modelLoadFailed ||
    AiErrorKind.onDeviceError => true,
    _ => false,
  };

  @override
  Future<AgentAnswer> ask(AskRequest request) async {
    final usable = await _candidates();
    if (usable.isEmpty) {
      _mode.value = AiMode.none;
      throw AiException(
        preference.value == AiModePreference.onDeviceOnly
            ? AiErrorKind.notConfigured
            : AiErrorKind.noConnection,
        cause: 'no engine available',
      );
    }
    _mode.value = usable.first.mode;
    final first = usable.first;
    DiagLog.instance.info(
      'AI',
      'Motor: ${first.mode.name} (val ${preference.value.name}, '
          'möjliga ${usable.map((c) => c.mode.name).join(', ')})',
    );
    try {
      return _stamp(await _run(first, request), first.mode, fellBack: false);
    } on AiException catch (e) {
      // One fallback, only for network-like failures, only in auto mode.
      if (!_isNetworkError(e) ||
          usable.length < 2 ||
          preference.value != AiModePreference.auto) {
        rethrow;
      }
      final second = usable[1];
      _mode.value = second.mode;
      DiagLog.instance.warn(
        'AI',
        'Byter från ${first.mode.name} till ${second.mode.name} efter '
            '${e.kind.name}${e.code == null ? '' : ' kod ${e.code}'}',
      );
      try {
        return _stamp(await _run(second, request), second.mode, fellBack: true);
      } on AiException catch (f) {
        // A fallback that could not even start says less than the first
        // engine's own failure.
        if (f.kind == AiErrorKind.noConnection ||
            f.kind == AiErrorKind.notConfigured) {
          throw e;
        }
        rethrow;
      }
    }
  }

  Future<AgentAnswer> _run(_Candidate c, AskRequest r) => c.analyzer.ask(
    AskRequest(
      question: r.question,
      thinkingLevel: r.thinkingLevel,
      mode: c.mode == AiMode.online
          ? AnalyzerMode.online
          : AnalyzerMode.offline,
      photos: r.photos,
      history: r.history,
      ideaMode: r.ideaMode,
    ),
  );

  AgentAnswer _stamp(AgentAnswer a, AiMode mode, {required bool fellBack}) {
    final notice = mode == AiMode.onDevice
        ? (fellBack ? fellBackToDeviceNotice : onDeviceNotice)
        : (fellBack ? fellBackToOnlineNotice : onlineNotice);
    return a.withNotices([notice]);
  }
}

class _Candidate {
  const _Candidate(this.mode, this.analyzer);
  final AiMode mode;
  final Analyzer analyzer;
}
