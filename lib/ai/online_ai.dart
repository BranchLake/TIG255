import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../diagnostics/diag_log.dart';
import '../language.dart';
import 'analyzer.dart';
import 'gemini/gemini_config.dart';
import 'gemini/gemini_engine.dart';
import 'groq/groq_config.dart';
import 'groq/groq_engine.dart';
import 'quota_tracker.dart';

export 'quota_tracker.dart' show OnlineService, QuotaTracker, QuotaStore;

/// Which service answers online. The user's choice in Mer → Online-tjänst.
enum OnlineAiChoice {
  /// Groq for text questions (search and answer), Gemini for questions
  /// with a photo. Gemini also takes over a text step Groq can't answer.
  auto,

  /// Gemini for everything.
  gemini,

  /// Groq for everything. Questions with a photo can't be answered.
  groq,
}

/// Reads and writes the chosen [OnlineAiChoice] by name. Tests use a fake.
abstract interface class OnlineAiStore {
  Future<String?> read();
  Future<void> write(String choice);
}

/// The "Online-tjänst" setting (Mer), kept on the phone, plus which services
/// have a key in this build.
class OnlineAiSettings {
  OnlineAiSettings({OnlineAiStore? store, bool? hasGemini, bool? hasGroq})
    : _store = store ?? _FileStore(),
      hasGemini = hasGemini ?? GeminiConfig.apiKey.trim().isNotEmpty,
      hasGroq = hasGroq ?? GroqConfig.apiKey.trim().isNotEmpty;

  static OnlineAiSettings instance = OnlineAiSettings();

  final OnlineAiStore _store;

  /// Whether this build has a key for Gemini / Groq.
  final bool hasGemini;
  final bool hasGroq;

  /// Whether any online service can be used.
  bool get hasAnyKey => hasGemini || hasGroq;

  /// The chosen service. [OnlineAiChoice.auto] until [load] has read the
  /// saved choice.
  final choice = ValueNotifier<OnlineAiChoice>(OnlineAiChoice.auto);

  Future<void>? _loading;

  /// Reads the saved choice (once).
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final saved = await _store.read();
    choice.value = OnlineAiChoice.values.firstWhere(
      (c) => c.name == saved,
      orElse: () => OnlineAiChoice.auto,
    );
  }

  /// Uses and saves [value].
  Future<void> select(OnlineAiChoice value) async {
    choice.value = value;
    await _store.write(value.name);
  }

  /// Whether [c] can be chosen in this build. Automatiskt works with one
  /// key too: it then uses that service for everything it can.
  bool canChoose(OnlineAiChoice c) => switch (c) {
    OnlineAiChoice.auto => hasAnyKey,
    OnlineAiChoice.gemini => hasGemini,
    OnlineAiChoice.groq => hasGroq,
  };

  static String label(OnlineAiChoice c) => switch (c) {
    OnlineAiChoice.auto => tr('Automatiskt', 'Automatic'),
    OnlineAiChoice.gemini => 'Gemini',
    OnlineAiChoice.groq => 'Groq',
  };

  static String description(OnlineAiChoice c) => switch (c) {
    OnlineAiChoice.auto => tr(
      'Groq för textfrågor, Gemini för frågor med bild',
      'Groq for text questions, Gemini for questions with a photo',
    ),
    OnlineAiChoice.gemini => tr(
      'Gemini för alla frågor',
      'Gemini for all questions',
    ),
    OnlineAiChoice.groq => tr(
      'Groq för alla frågor. Kan inte läsa bilder.',
      'Groq for all questions. Cannot read photos.',
    ),
  };

  /// The saved choice when it names a service this build has no key for
  /// while another service does have one, e.g. Gemini was saved and a newer
  /// build only has a Groq key. Null otherwise, also when no service has a
  /// key at all. The choice is never changed here: the user picks again.
  OnlineAiChoice? get staleChoice {
    final c = choice.value;
    return hasAnyKey && !canChoose(c) ? c : null;
  }

  /// Why a service can't be used: this build has no key for it. The one
  /// text for a missing online key, in Mer and in the AI-läge picker.
  static String get noKeyReason => tr(
    'Saknar nyckel i den här versionen av appen.',
    'No key in this version of the app.',
  );

  /// Mer's warning when the saved service has lost its key ([staleChoice]).
  static String staleWarning(OnlineAiChoice c) => tr(
    '${label(c)} saknar nyckel i den här versionen av appen. '
        'Välj en annan tjänst.',
    '${label(c)} has no key in this version of the app. '
        'Choose another service.',
  );

  /// The AI-läge picker's reason for Online-AI when [staleChoice] is set.
  static String staleReason(OnlineAiChoice c) => tr(
    'Den valda online-tjänsten (${label(c)}) saknar nyckel. '
        'Byt under Mer, Online-tjänst.',
    'The chosen online service (${label(c)}) has no key. '
        'Change it under More, Online service.',
  );
}

class _FileStore implements OnlineAiStore {
  Future<File> _file() async =>
      File('${(await getApplicationSupportDirectory()).path}/online_ai.txt');

  @override
  Future<String?> read() async {
    try {
      return (await (await _file()).readAsString()).trim();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String choice) async {
    try {
      await (await _file()).writeAsString(choice);
    } catch (_) {
      // Not saved: the choice still holds until the app closes.
    }
  }
}

/// [ChatEngine] that sends each turn to Gemini or Groq by
/// [OnlineAiSettings.choice]:
///
/// - A conversation with a photo goes to Gemini (Groq takes no images).
///   The photo sits in the first message, so every turn of the same
///   question goes the same way.
/// - In [OnlineAiChoice.auto], a text turn goes to Groq, and to Gemini
///   when Groq is rate limited, down or too slow. Gemini then gets Groq's
///   earlier tool calls rebuilt (see `GeminiEngine`).
/// - A service that hits its daily limit ([AiErrorKind.quotaExhausted]) is
///   marked in [quota] and skipped until it resets: a turn that needs it
///   fails at once with [AiErrorKind.quotaExhausted], without a request,
///   and never goes to the other service. `SwitchingAnalyzer` then lets
///   the phone answer (AI-läge Automatiskt only).
class RoutingEngine implements ChatEngine {
  RoutingEngine({this.gemini, this.groq, this.settingsOverride, this._quota});

  /// Null when this build has no key for it.
  final ChatEngine? gemini;
  final ChatEngine? groq;

  /// Replaces [OnlineAiSettings.instance]. For tests.
  final OnlineAiSettings? settingsOverride;

  final QuotaTracker? _quota;

  /// Which service has used up its daily limit. [QuotaTracker.instance]
  /// unless one was given (tests).
  QuotaTracker get quota => _quota ?? QuotaTracker.instance;

  OnlineAiSettings get settings =>
      settingsOverride ?? OnlineAiSettings.instance;

  static bool _hasPhotos(EngineConversation conversation) =>
      conversation.messages.any((m) => m is UserMessage && m.photos.isNotEmpty);

  /// The engine a question with or without [photos] needs: the first one
  /// [route] tries.
  ChatEngine? _primary({required bool photos}) =>
      switch (settings.choice.value) {
        OnlineAiChoice.gemini => gemini,
        OnlineAiChoice.groq => groq,
        // Groq can't read the photo, so it is only a last resort to say so.
        OnlineAiChoice.auto when photos => gemini ?? groq,
        OnlineAiChoice.auto => groq ?? gemini,
      };

  OnlineService? _service(ChatEngine e) => identical(e, gemini)
      ? OnlineService.gemini
      : identical(e, groq)
      ? OnlineService.groq
      : null;

  bool _usedUp(ChatEngine e) {
    final s = _service(e);
    return s != null && quota.isUsedUp(s);
  }

  /// Whether the service a question with or without [photos] needs has
  /// used up its daily limit. Never throws. The saved state is read once at
  /// app start (`main`, [QuotaTracker.load]); this never waits for files.
  Future<bool> usedUp({required bool photos}) async {
    try {
      final p = _primary(photos: photos);
      return p != null && _usedUp(p);
    } catch (_) {
      return false;
    }
  }

  /// The engines to try for [conversation], in order.
  @visibleForTesting
  List<ChatEngine> route(EngineConversation conversation) {
    final photos = _hasPhotos(conversation);
    final primary = _primary(photos: photos);
    return [
      ?primary,
      if (settings.choice.value == OnlineAiChoice.auto &&
          !photos &&
          identical(primary, groq))
        ?gemini,
    ];
  }

  static bool _tryNext(AiException e) => switch (e.kind) {
    AiErrorKind.rateLimited ||
    AiErrorKind.modelUnavailable ||
    AiErrorKind.serviceError ||
    AiErrorKind.timeout => true,
    _ => false,
  };

  static String _name(ChatEngine e) => switch (e) {
    GeminiEngine() => 'Gemini',
    GroqEngine() => 'Groq',
    _ => e.runtimeType.toString(),
  };

  Future<T> _run<T>(
    EngineConversation conversation,
    Future<T> Function(ChatEngine engine) call,
  ) async {
    final route = this.route(conversation);
    if (route.isEmpty) {
      throw const AiException(
        AiErrorKind.notConfigured,
        cause: 'no key for the chosen online AI',
      );
    }
    // The service the question needs is used up: no request, and not the
    // other service either.
    final needed = _service(route.first);
    final until = needed == null ? null : quota.usedUpUntil(needed);
    if (until != null) {
      DiagLog.instance.warn(
        'Online-AI',
        '${_name(route.first)}: dagskvoten är slut till '
            '${until.toUtc().toIso8601String()}, ingen förfrågan skickas',
      );
      throw AiException(
        AiErrorKind.quotaExhausted,
        cause: '${_name(route.first)} used up',
      );
    }
    final engines = [route.first, ...route.skip(1).where((e) => !_usedUp(e))];
    for (var i = 0; ; i++) {
      try {
        return await call(engines[i]);
      } on AiException catch (e) {
        final error = '${e.kind.name}${e.code == null ? '' : ' kod ${e.code}'}';
        final service = _service(engines[i]);
        if (e.kind == AiErrorKind.quotaExhausted && service != null) {
          quota.markUsedUp(
            service,
            wait: e.cause is Duration ? e.cause as Duration : null,
          );
        }
        if (i == engines.length - 1 || !_tryNext(e)) {
          DiagLog.instance.warn(
            'Online-AI',
            '${_name(engines[i])} gav $error (val ${settings.choice.value.name})',
          );
          rethrow;
        }
        DiagLog.instance.warn(
          'Online-AI',
          '${_name(engines[i])} gav $error, provar ${_name(engines[i + 1])}',
        );
      }
    }
  }

  @override
  Future<EngineAvailability> availability() async {
    final engines = switch (settings.choice.value) {
      OnlineAiChoice.gemini => [?gemini],
      OnlineAiChoice.groq => [?groq],
      OnlineAiChoice.auto => [?groq, ?gemini],
    };
    for (final e in engines) {
      final a = await e.availability();
      if (a.isAvailable) return a;
    }
    return EngineAvailability.unavailable(
      const AiException(AiErrorKind.notConfigured).message,
    );
  }

  @override
  Future<ModelMessage> toolTurn(
    EngineConversation conversation, {
    required List<ToolSpec> tools,
    required ThinkingLevel thinking,
  }) => _run(
    conversation,
    (e) => e.toolTurn(conversation, tools: tools, thinking: thinking),
  );

  @override
  Future<String> jsonTurn(
    EngineConversation conversation, {
    required Map<String, Object?> schema,
    required ThinkingLevel thinking,
  }) => _run(
    conversation,
    (e) => e.jsonTurn(conversation, schema: schema, thinking: thinking),
  );
}

/// Wiring for the app.
abstract final class OnlineAi {
  /// Whether this build has a key for any online service.
  static bool get hasKey => OnlineAiSettings.instance.hasAnyKey;

  /// The server the network check tries: the service text questions use.
  static Uri get reachabilityUri =>
      (OnlineAiSettings.instance.hasGroq
              ? GroqConfig.baseUri
              : GeminiConfig.baseUri)
          .replace(path: '/');

  /// The online engine, with the services this build has keys for.
  static ChatEngine engine() => RoutingEngine(
    gemini: OnlineAiSettings.instance.hasGemini ? GeminiEngine() : null,
    groq: OnlineAiSettings.instance.hasGroq ? GroqEngine() : null,
  );
}
