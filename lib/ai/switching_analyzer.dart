import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../agent/agent_analyzer.dart';
import '../diagnostics/diag_log.dart';
import '../language.dart';
import 'ai_mode_settings.dart';
import 'analyzer.dart';
import 'online_ai.dart';

export 'ai_mode_settings.dart' show AiModePreference;

/// Which AI answers now. Feeds the AI status chip (README §5).
enum AiMode {
  /// Gemma on the phone.
  onDevice,

  /// The online AI (Gemini or Groq) over the network.
  online,

  /// No engine can answer.
  none;

  /// The chip text.
  String get label => switch (this) {
    AiMode.onDevice => tr('AI på telefonen', 'AI on the phone'),
    AiMode.online => tr('Online-AI', 'Online AI'),
    AiMode.none => tr('Ingen AI', 'No AI'),
  };
}

/// Why an engine can't be picked right now, in the app's language; null
/// when it can.
typedef AiChoiceBlockers = ({String? online, String? onDevice});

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

/// [Analyzer] that picks the online AI when online and Gemma when offline, and
/// falls back to the other engine once when the chosen one fails with a
/// network error. Each answer carries a notice saying who answered.
///
/// In AI-läge Automatiskt, a question whose online service has used up its
/// daily limit goes to Gemma, and so does a question that hits the limit
/// (see [RoutingEngine]); the answer says so ([quotaToDeviceNotice]).
class SwitchingAnalyzer implements Analyzer {
  SwitchingAnalyzer({
    required this.online,
    required this.onDevice,
    required this.probe,
    AiModeSettings? settings,
    this.onlineSettingsOverride,
  }) : _ownsSettings = settings == null,
       settings = settings ?? AiModeSettings(store: MemoryAiModeStore());

  /// Replaces [OnlineAiSettings.instance]. For tests.
  final OnlineAiSettings? onlineSettingsOverride;

  /// The saved online service (Mer → Online-tjänst), to tell a lost key
  /// apart from no key at all.
  OnlineAiSettings get onlineSettings =>
      onlineSettingsOverride ?? OnlineAiSettings.instance;

  /// The online AI (an `AgentAnalyzer` over `OnlineAi.engine()`, which
  /// routes to Gemini or Groq). Unavailable when no key fits the chosen
  /// online service.
  final Analyzer online;

  /// Gemma (an `AgentAnalyzer` over `GemmaEngine`).
  final Analyzer onDevice;
  final NetworkProbe probe;

  static String get onDeviceNotice => tr(
    'Svar från AI på telefonen (offline)',
    'Answer from AI on the phone (offline)',
  );
  static String get onlineNotice =>
      tr('Svar från online-AI', 'Answer from online AI');
  static String get fellBackToDeviceNotice => tr(
    'Svar från AI på telefonen (offline). Online-AI kunde inte nås.',
    'Answer from AI on the phone (offline). Online AI could not be reached.',
  );

  /// Gemma answered because the online service's daily limit is used up.
  static String get quotaToDeviceNotice => tr(
    'Svar från AI på telefonen. Online-AI:s dagskvot är slut.',
    "Answer from AI on the phone. The online AI's daily quota is used up.",
  );
  static String get fellBackToOnlineNotice => tr(
    'Svar från online-AI. AI på telefonen kunde inte svara.',
    'Answer from online AI. AI on the phone could not answer.',
  );
  static String get noAiText => tr(
    'Ingen AI är tillgänglig just nu. Guiden fungerar ändå.',
    'No AI is available right now. The guide still works.',
  );

  /// Online-AI is chosen, but there is no internet.
  static String get onlineOfflineText => tr(
    'Ingen internetanslutning. Online-AI kan inte användas just nu. '
        'Guiden fungerar ändå.',
    'No internet connection. Online AI cannot be used right now. '
        'The guide still works.',
  );

  /// The Ask page's notice when the user has chosen "Ingen AI".
  static String get aiOffText => tr(
    'AI är avstängd (Ingen AI). Guiden och källorna fungerar som vanligt.',
    'AI is turned off (No AI). The guide and the sources work as usual.',
  );

  /// Picker reasons for Online-AI. [noKeyReason] is shown when [online]
  /// reports unavailable, i.e. no online service (Gemini or Groq) is usable.
  /// When the saved service lost its key but another has one, the picker
  /// names it instead ([OnlineAiSettings.staleReason]).
  static String get noInternetReason =>
      tr('Ingen internetanslutning', 'No internet connection');
  static String get noKeyReason => OnlineAiSettings.noKeyReason;

  final _mode = ValueNotifier<AiMode>(AiMode.none);

  /// The saved AI choice. Shared with the chip's picker and *Mer*.
  final AiModeSettings settings;
  final bool _ownsSettings;

  /// The user's choice; see [settings].
  ValueNotifier<AiModePreference> get preference => settings.preference;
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
    if (_ownsSettings) settings.dispose();
  }

  /// Applies and saves [value]; [mode] follows.
  Future<void> select(AiModePreference value) => settings.select(value);

  /// Checks the network and both engines, for the picker. Never throws.
  Future<AiChoiceBlockers> blockers() async {
    final results = await Future.wait([
      probe.isOnline().catchError((_) => false),
      _reasonOf(online),
      _reasonOf(onDevice),
    ]);
    final isOnline = results[0] as bool;
    final onlineReason = results[1] as String?;
    return (
      online: onlineReason != null
          ? _noKeyReason()
          : (isOnline ? null : noInternetReason),
      onDevice: results[2] as String?,
    );
  }

  /// [noKeyReason], or the stale-key reason naming the saved service.
  String _noKeyReason() {
    try {
      final stale = onlineSettings.staleChoice;
      return stale == null ? noKeyReason : OnlineAiSettings.staleReason(stale);
    } catch (_) {
      return noKeyReason;
    }
  }

  /// Whether the online service a question with or without [photos] needs
  /// has used up its daily limit. Never throws.
  Future<bool> _onlineUsedUp({required bool photos}) async {
    try {
      final a = online;
      final engine = a is AgentAnalyzer ? a.engine : null;
      return engine is RoutingEngine && await engine.usedUp(photos: photos);
    } catch (_) {
      return false;
    }
  }

  /// The engines that can answer now, in order, with the Swedish reason
  /// to show when there is none. Online-AI needs the internet: the online
  /// engines' own check only looks at the key, so the probe decides (README §5).
  ///
  /// In Automatiskt, when the online service a question with or without
  /// [photos] needs has used up its daily limit, only the phone is offered
  /// ([_Check.quota]); without it, the quota message is the reason.
  Future<_Check> _check({bool photos = false}) async {
    final pref = preference.value;
    if (pref == AiModePreference.none) {
      return _Check([], aiOffText, AiErrorKind.notConfigured);
    }
    final isOnline = await probe.isOnline().catchError((_) => false);
    final online = _Candidate(AiMode.online, this.online);
    final device = _Candidate(AiMode.onDevice, onDevice);
    final order = switch (pref) {
      AiModePreference.onlineOnly => [online],
      AiModePreference.onDeviceOnly => [device],
      AiModePreference.auto => isOnline ? [online, device] : [device],
      AiModePreference.none => <_Candidate>[],
    };
    final usable = <_Candidate>[];
    String? firstReason;
    for (final c in order) {
      if (c.mode == AiMode.online && !isOnline) continue;
      final reason = await _reasonOf(c.analyzer);
      if (reason == null) {
        usable.add(c);
      } else {
        firstReason ??= reason;
      }
    }
    if (pref == AiModePreference.auto &&
        usable.isNotEmpty &&
        usable.first.mode == AiMode.online &&
        await _onlineUsedUp(photos: photos)) {
      final rest = usable.skip(1).toList();
      return _Check(
        rest,
        const AiException(AiErrorKind.quotaExhausted).message,
        AiErrorKind.quotaExhausted,
        quota: true,
      );
    }
    return switch (pref) {
      AiModePreference.onlineOnly when !isOnline => _Check(
        usable,
        onlineOfflineText,
        AiErrorKind.noConnection,
      ),
      AiModePreference.onlineOnly || AiModePreference.onDeviceOnly => _Check(
        usable,
        firstReason ?? noAiText,
        AiErrorKind.notConfigured,
      ),
      _ => _Check(usable, noAiText, AiErrorKind.noConnection),
    };
  }

  /// Null when [a] can answer, else its Swedish reason. Never throws.
  static Future<String?> _reasonOf(Analyzer a) async {
    try {
      final av = await a.availability();
      return av.isAvailable ? null : (av.reason ?? noAiText);
    } catch (_) {
      return noAiText;
    }
  }

  /// Checks the network and the engines and updates [mode].
  Future<void> refresh() async {
    await _refresh();
  }

  Future<_Check?> _refresh() async {
    final asked = preference.value;
    final check = await _check();
    // The choice changed while checking: that change's refresh decides.
    if (preference.value != asked) return null;
    _mode.value = check.usable.isEmpty ? AiMode.none : check.usable.first.mode;
    return check;
  }

  @override
  Future<EngineAvailability> availability() async {
    final check = await _refresh() ?? await _check();
    return check.usable.isEmpty
        ? EngineAvailability.unavailable(check.reason)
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
    final photos = request.photos.isNotEmpty;
    final check = await _check(photos: photos);
    final usable = check.usable;
    if (check.quota) {
      DiagLog.instance.warn(
        'AI',
        usable.isEmpty
            ? 'Online-AI:s dagskvot är slut och AI på telefonen kan inte '
                  'svara (bild: ${photos ? 'ja' : 'nej'})'
            : 'Online-AI:s dagskvot är slut: AI på telefonen svarar '
                  '(bild: ${photos ? 'ja' : 'nej'})',
      );
    }
    if (usable.isEmpty) {
      _mode.value = AiMode.none;
      throw AiUnavailableException(check.kind, check.reason);
    }
    _mode.value = usable.first.mode;
    final first = usable.first;
    DiagLog.instance.info(
      'AI',
      'Motor: ${first.mode.name} (val ${preference.value.name}, '
          'möjliga ${usable.map((c) => c.mode.name).join(', ')})',
    );
    try {
      final answer = await _run(first, request);
      return check.quota
          ? answer.withNotices([quotaToDeviceNotice])
          : _stamp(answer, first.mode, fellBack: false);
    } on AiException catch (e) {
      // One fallback, only for network-like failures, only in auto mode.
      // Auto offers the phone after online, never the other way round, so
      // the fallback always lands on the phone.
      if (!_isNetworkError(e) ||
          usable.length < 2 ||
          preference.value != AiModePreference.auto) {
        rethrow;
      }
      final second = usable[1];
      _mode.value = second.mode;
      final quota = e.kind == AiErrorKind.quotaExhausted;
      DiagLog.instance.warn(
        'AI',
        quota
            ? 'Online-AI:s dagskvot är slut: AI på telefonen svarar '
                  '(bild: ${photos ? 'ja' : 'nej'})'
            : 'Byter från ${first.mode.name} till ${second.mode.name} efter '
                  '${e.kind.name}${e.code == null ? '' : ' kod ${e.code}'}',
      );
      try {
        final answer = await _run(second, request);
        return quota
            ? answer.withNotices([quotaToDeviceNotice])
            : _stamp(answer, second.mode, fellBack: true);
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

/// No engine can answer; [message] says why, in Swedish.
class AiUnavailableException extends AiException {
  const AiUnavailableException(super.kind, this.reason)
    : super(cause: 'no engine available');

  final String reason;

  @override
  String get message => reason;
}

class _Check {
  const _Check(this.usable, this.reason, this.kind, {this.quota = false});

  final List<_Candidate> usable;

  /// Why [usable] is empty, in Swedish.
  final String reason;
  final AiErrorKind kind;

  /// The online service the question needs has used up its daily limit,
  /// so [usable] holds the phone only (or nothing).
  final bool quota;
}

class _Candidate {
  const _Candidate(this.mode, this.analyzer);
  final AiMode mode;
  final Analyzer analyzer;
}
