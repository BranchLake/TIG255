import 'package:material_ui/material_ui.dart';

import '../language.dart';
import 'theme.dart';
import 'widgets/shelter_app_bar.dart';

/// The app's name, as on the Android launcher. The same in both languages.
const appTitle = 'Skyddsrum 48h';

/// The locale in use: the language chosen in the app, never the phone's.
/// Flutter's own texts (tooltips, dialogs, date pickers) follow it.
Locale get appLocale => currentLanguage.locale;

/// Every language the app can be in. Only [appLocale] is used at a time.
final appLocales = [for (final l in AppLanguage.values) l.locale];

/// Shown instead of the app when no database can be opened at all, not
/// even in memory. The app can't work without one, but it must not crash.
class StorageErrorApp extends StatelessWidget {
  const StorageErrorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: appTitle,
      debugShowCheckedModeBanner: false,
      locale: appLocale,
      supportedLocales: appLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: buildShelterTheme(),
      home: Builder(builder: (context) {
        final theme = Theme.of(context);
        return Scaffold(
          appBar: AppBar(
            leading: const Padding(
              padding: EdgeInsets.only(left: 16),
              child: Center(child: ShelterSymbol()),
            ),
            leadingWidth: 48,
            titleSpacing: 8,
            title: const Text(appTitle),
          ),
          body: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Icon(Icons.error_outline,
                  size: 48, color: theme.colorScheme.error),
              const SizedBox(height: 16),
              Text(
                tr('Appen kunde inte starta', 'The app could not start'),
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                tr(
                  'Appen kan inte spara eller läsa data på telefonen. '
                      'Stäng appen och öppna den igen. Hjälper inte det, '
                      'starta om telefonen eller installera om appen.',
                  'The app cannot save or read data on the phone. Close '
                      'the app and open it again. If that does not help, '
                      'restart the phone or reinstall the app.',
                ),
                style: theme.textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        );
      }),
    );
  }
}
