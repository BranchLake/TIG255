import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

/// The app's languages. The app uses one at a time: the one chosen under
/// Mer → Språk, never the phone's language. Swedish is the default.
///
/// The app's own texts change, and so do the guide's phases and steps.
/// AI answers and the quotes from the sources stay Swedish.
enum AppLanguage {
  sv(Locale('sv', 'SE')),
  en(Locale('en', 'GB'));

  const AppLanguage(this.locale);

  final Locale locale;

  /// The language's name in itself, so it can be found in either language.
  String get nativeName => switch (this) {
    AppLanguage.sv => 'Svenska',
    AppLanguage.en => 'English',
  };
}

/// Reads and writes the chosen [AppLanguage] by name. Tests use a fake.
abstract interface class LanguageStore {
  Future<String?> read();
  Future<void> write(String language);
}

/// The "Språk" setting (Mer), kept on the phone.
class LanguageSettings {
  LanguageSettings({LanguageStore? store}) : _store = store ?? _FileStore();

  static LanguageSettings instance = LanguageSettings();

  final LanguageStore _store;

  /// The language in use. Swedish until [load] has read the saved choice.
  final language = ValueNotifier<AppLanguage>(AppLanguage.sv);

  Future<void>? _loading;

  /// Reads the saved choice (once).
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final saved = await _store.read();
    language.value = AppLanguage.values.firstWhere(
      (l) => l.name == saved,
      orElse: () => AppLanguage.sv,
    );
  }

  /// Uses and saves [value].
  Future<void> select(AppLanguage value) async {
    language.value = value;
    await _store.write(value.name);
  }
}

class _FileStore implements LanguageStore {
  Future<File> _file() async =>
      File('${(await getApplicationSupportDirectory()).path}/language.txt');

  @override
  Future<String?> read() async {
    try {
      return (await (await _file()).readAsString()).trim();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String language) async {
    try {
      await (await _file()).writeAsString(language);
    } catch (_) {
      // Not saved: the choice still holds until the app closes.
    }
  }
}

/// The language in use.
AppLanguage get currentLanguage => LanguageSettings.instance.language.value;

/// Whether the app is in English.
bool get isEnglish => currentLanguage == AppLanguage.en;

/// [sv] or [en], by the language in use. Every text of the app's own goes
/// through this, with the Swedish text first.
String tr(String sv, String en) => isEnglish ? en : sv;

/// Rebuilds every widget, so texts made with [tr] follow a new language
/// without losing the screen the user is on.
void rebuildAllWidgets() {
  void mark(Element e) {
    e.markNeedsBuild();
    e.visitChildren(mark);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(mark);
}
