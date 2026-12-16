import 'package:material_ui/material_ui.dart';

import 'theme.dart';
import 'widgets/shelter_app_bar.dart';
import 'design/tape.dart';

/// The app's name, as on the Android launcher.
const appTitle = 'Skyddsrum 48h';

/// The only locale: the app is Swedish only.
const appLocale = Locale('sv', 'SE');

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
      supportedLocales: const [appLocale],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: buildShelterTheme(),
      darkTheme: buildShelterDarkTheme(),
      home: Builder(builder: (context) {
        final theme = Theme.of(context);
        return Scaffold(
          appBar: AppBar(
            leading: const Padding(
              padding: EdgeInsets.only(left: 16),
              child: Center(child: ShelterSymbol(size: 30)),
            ),
            leadingWidth: 48,
            titleSpacing: 8,
            title: const Text(appTitle),
            bottom: hazardBottom,
          ),
          body: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Icon(Icons.error_outline,
                  size: 48, color: theme.colorScheme.error),
              const SizedBox(height: 16),
              Text(
                'Appen kunde inte starta',
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'Appen kan inte spara eller läsa data på telefonen. '
                'Stäng appen och öppna den igen. Hjälper inte det, starta '
                'om telefonen eller installera om appen.',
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
