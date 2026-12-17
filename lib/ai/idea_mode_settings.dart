import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Reads and writes the Idéläge choice. Tests use a fake.
abstract interface class IdeaModeStore {
  Future<bool?> read();
  Future<void> write(bool enabled);
}

/// The "Idéläge" switch in Fråga (README §4): the AI may also suggest
/// improvised solutions and ideas outside the sources. Off by default, and
/// kept on the phone.
class IdeaModeSettings {
  IdeaModeSettings({IdeaModeStore? store}) : _store = store ?? _FileStore();

  static IdeaModeSettings instance = IdeaModeSettings();

  final IdeaModeStore _store;

  /// Off until [load] has read the saved choice.
  final enabled = ValueNotifier<bool>(false);

  Future<void>? _loading;

  /// Reads the saved choice (once).
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final saved = await _store.read();
    if (saved != null) enabled.value = saved;
  }

  Future<void> set(bool value) async {
    enabled.value = value;
    await _store.write(value);
  }
}

class _FileStore implements IdeaModeStore {
  Future<File> _file() async =>
      File('${(await getApplicationSupportDirectory()).path}/idea_mode.txt');

  @override
  Future<bool?> read() async {
    try {
      return switch ((await (await _file()).readAsString()).trim()) {
        'on' => true,
        'off' => false,
        _ => null,
      };
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(bool enabled) async {
    try {
      await (await _file()).writeAsString(enabled ? 'on' : 'off');
    } catch (_) {
      // Not saved: the choice still holds until the app closes.
    }
  }
}
