import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../language.dart';

/// The user's AI choice (the AI status chip and *Mer*). README §5: switching
/// is automatic, and a setting can force a mode.
enum AiModePreference {
  /// Online when there is internet, else the phone, with one fallback.
  auto,

  /// Only the online AI (Gemini or Groq, see `OnlineAi`).
  onlineOnly,

  /// Only Gemma on the phone.
  onDeviceOnly,

  /// No AI at all: the guide, the sources and keyword search only.
  none;

  /// The text in the picker, in the app's language, in this order.
  String get label => switch (this) {
    auto => tr('Automatiskt', 'Automatic'),
    onlineOnly => tr('Online-AI', 'Online AI'),
    onDeviceOnly => tr('AI på telefonen', 'AI on the phone'),
    none => tr('Ingen AI', 'No AI'),
  };
}

/// Reads and writes the saved choice. Tests use [MemoryAiModeStore].
abstract interface class AiModeStore {
  Future<String?> read();
  Future<void> write(String value);
}

/// Keeps the choice in memory only.
class MemoryAiModeStore implements AiModeStore {
  MemoryAiModeStore([this.saved]);

  String? saved;

  @override
  Future<String?> read() async => saved;

  @override
  Future<void> write(String value) async => saved = value;
}

/// The "AI-läge" setting, kept on the phone. One source of truth for the
/// chip's picker, *Mer* and the switching analyzer.
class AiModeSettings {
  AiModeSettings({AiModeStore? store}) : _store = store ?? _FileStore();

  static AiModeSettings instance = AiModeSettings();

  final AiModeStore _store;

  /// The chosen mode. [AiModePreference.auto] until [load] has read the
  /// saved choice.
  final preference = ValueNotifier<AiModePreference>(AiModePreference.auto);

  Future<void>? _loading;
  bool _selected = false;

  /// Reads the saved choice (once). Unknown or missing: automatic.
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    String? saved;
    try {
      saved = await _store.read();
    } catch (_) {
      saved = null;
    }
    // A choice made while loading wins over the saved one.
    if (_selected) return;
    preference.value = parse(saved);
  }

  /// The preference for a saved [value]; automatic when unknown.
  static AiModePreference parse(String? value) => AiModePreference.values
      .firstWhere((p) => p.name == value?.trim(), orElse: () => AiModePreference.auto);

  /// Applies [value] at once and saves it.
  Future<void> select(AiModePreference value) async {
    _selected = true;
    preference.value = value;
    try {
      await _store.write(value.name);
    } catch (_) {
      // Not saved: the choice still holds until the app closes.
    }
  }

  void dispose() => preference.dispose();
}

class _FileStore implements AiModeStore {
  Future<File> _file() async =>
      File('${(await getApplicationSupportDirectory()).path}/ai_mode.txt');

  @override
  Future<String?> read() async {
    try {
      return (await (await _file()).readAsString()).trim();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String value) async {
    try {
      await (await _file()).writeAsString(value);
    } catch (_) {
      // Not saved: the choice still holds until the app closes.
    }
  }
}
