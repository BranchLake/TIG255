import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../diagnostics/diag_log.dart';

/// The online services that have a daily limit.
enum OnlineService {
  groq('Groq'),
  gemini('Gemini');

  const OnlineService(this.label);

  /// For logs.
  final String label;
}

/// Reads and writes the saved used-up times. Tests use none (memory only).
abstract interface class QuotaStore {
  Future<String?> read();
  Future<void> write(String data);
}

/// Remembers which online service has hit its daily limit (credits or
/// quota used up), and until when, so later questions skip it instead of
/// calling it again on every question and every tool turn.
///
/// - Gemini resets at midnight Pacific Time; [geminiReset] uses the next
///   08:00 UTC.
/// - Groq says how long to wait ("Please try again in 1m30s" or
///   `retry-after`); without that, [groqDefaultWait].
class QuotaTracker {
  QuotaTracker({this._store, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  /// The app's tracker, saved in a small file in app support.
  static QuotaTracker instance = QuotaTracker(store: _FileQuotaStore());

  /// Groq's wait when its reply doesn't say.
  static const groqDefaultWait = Duration(hours: 1);

  /// The shortest wait, so a used-up service is never called again on the
  /// next tool turn.
  static const minWait = Duration(minutes: 1);

  final QuotaStore? _store;
  final DateTime Function() _now;
  final _until = <OnlineService, DateTime>{};
  Future<void>? _loading;

  /// Reads the saved state (once). Never throws. `main` awaits it at app
  /// start; routing never waits for it.
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final store = _store;
    if (store == null) return;
    try {
      final raw = await store.read();
      if (raw == null || raw.trim().isEmpty) return;
      final json = jsonDecode(raw);
      if (json is! Map) return;
      for (final s in OnlineService.values) {
        final t = DateTime.tryParse('${json[s.name]}');
        // A mark made while loading is newer than the saved one.
        if (t != null && t.isAfter(_now())) _until.putIfAbsent(s, () => t);
      }
    } catch (_) {
      // Unreadable: start with nothing used up.
    }
  }

  /// Until when [s] is used up, or null when it can be called.
  DateTime? usedUpUntil(OnlineService s) {
    final t = _until[s];
    if (t == null) return null;
    if (_now().isBefore(t)) return t;
    _until.remove(s);
    DiagLog.instance.info('Online-AI', '${s.label}: dagskvoten är återställd');
    return null;
  }

  bool isUsedUp(OnlineService s) => usedUpUntil(s) != null;

  /// Marks [s] used up. [wait] is how long the service said to wait (Groq
  /// only; Gemini always resets at [geminiReset]).
  void markUsedUp(OnlineService s, {Duration? wait}) {
    final now = _now();
    final until = switch (s) {
      OnlineService.gemini => geminiReset(now),
      OnlineService.groq => now.add(_atLeast(wait ?? groqDefaultWait)),
    };
    _until[s] = until;
    DiagLog.instance.warn(
      'Online-AI',
      '${s.label}: dagskvoten är slut, hoppas över till '
          '${until.toUtc().toIso8601String()}',
    );
    _save();
  }

  static Duration _atLeast(Duration d) => d < minWait ? minWait : d;

  /// The next 08:00 UTC after [now]: midnight Pacific (standard) Time, when
  /// Gemini's daily quota resets.
  static DateTime geminiReset(DateTime now) {
    final utc = now.toUtc();
    final today = DateTime.utc(utc.year, utc.month, utc.day, 8);
    return utc.isBefore(today) ? today : today.add(const Duration(days: 1));
  }

  Future<void> _save() async {
    final store = _store;
    if (store == null) return;
    try {
      await store.write(
        jsonEncode({
          for (final e in _until.entries)
            e.key.name: e.value.toUtc().toIso8601String(),
        }),
      );
    } catch (_) {
      // Not saved: the state still holds until the app closes.
    }
  }
}

class _FileQuotaStore implements QuotaStore {
  Future<File> _file() async =>
      File('${(await getApplicationSupportDirectory()).path}/ai_quota.json');

  @override
  Future<String?> read() async {
    try {
      return await (await _file()).readAsString();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String data) async {
    try {
      await (await _file()).writeAsString(data);
    } catch (_) {
      // Not saved.
    }
  }
}
