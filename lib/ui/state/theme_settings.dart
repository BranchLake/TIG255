import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// Reads and writes the chosen [ThemeMode] by name. Tests use a fake.
abstract interface class ThemeModeStore {
  Future<String?> read();
  Future<void> write(String mode);
}

/// The "Utseende" setting (Mer): follow the phone, light or dark. Kept on
/// the phone.
class ThemeSettings {
  ThemeSettings({ThemeModeStore? store}) : _store = store ?? _FileStore();

  static ThemeSettings instance = ThemeSettings();

  final ThemeModeStore _store;

  /// The chosen mode. Follows the phone until [load] has read the saved
  /// choice.
  final mode = ValueNotifier<ThemeMode>(ThemeMode.system);

  Future<void>? _loading;

  /// Reads the saved choice (once).
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final saved = await _store.read();
    mode.value = ThemeMode.values.firstWhere(
      (m) => m.name == saved,
      orElse: () => ThemeMode.system,
    );
  }

  /// Uses and saves [value].
  Future<void> select(ThemeMode value) async {
    mode.value = value;
    await _store.write(value.name);
  }

  static String label(ThemeMode m) => switch (m) {
    ThemeMode.system => 'Följ telefonen',
    ThemeMode.light => 'Ljust',
    ThemeMode.dark => 'Mörkt',
  };
}

class _FileStore implements ThemeModeStore {
  Future<File> _file() async =>
      File('${(await getApplicationSupportDirectory()).path}/theme_mode.txt');

  @override
  Future<String?> read() async {
    try {
      return (await (await _file()).readAsString()).trim();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String mode) async {
    try {
      await (await _file()).writeAsString(mode);
    } catch (_) {
      // Not saved: the choice still holds until the app closes.
    }
  }
}
