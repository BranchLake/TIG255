import 'package:material_ui/material_ui.dart';

import 'ai/gemma_service.dart';
import 'ai/model_installer.dart';
import 'storage/storage.dart';
import 'ui/setup/setup_flow.dart';
import 'ui/shell/main_shell.dart';
import 'ui/state/app_scope.dart';
import 'ui/state/model_status.dart';
import 'ui/state/profile_controller.dart';
import 'ui/storage_error_app.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(await createApp());
}

/// Opens the database and returns the app to run. Never throws:
///
/// - If the database file can't be opened, the app runs on an in-memory
///   database and warns that nothing is saved ([ShelterApp.storageAvailable]).
/// - If even that fails (e.g. SQLite itself can't load), it returns a
///   Swedish error screen instead of crashing.
Future<Widget> createApp({
  Future<ShelterDatabase> Function() openDefault =
      ShelterDatabase.openDefault,
  ShelterDatabase Function() openInMemory = ShelterDatabase.openInMemory,
  ModelInstaller? installer,
}) async {
  try {
    return ShelterApp(database: await openDefault(), installer: installer);
  } catch (e) {
    debugPrint('Could not open the database file, using memory: $e');
  }
  try {
    return ShelterApp(
      database: openInMemory(),
      installer: installer,
      storageAvailable: false,
    );
  } catch (e) {
    debugPrint('Could not open any database: $e');
    return const StorageErrorApp();
  }
}

class ShelterApp extends StatefulWidget {
  const ShelterApp({
    super.key,
    required this.database,
    this.installer,
    this.libraryVersion,
    this.storageAvailable = true,
    this.home,
  });

  final ShelterDatabase database;

  /// The on-device model installer. Defaults to [GemmaService.instance].
  final ModelInstaller? installer;

  /// Version of the bundled library, shown under Mer. Null shows "–".
  final String? libraryVersion;

  /// False when [database] is only in memory, so nothing survives a
  /// restart. The setup steps and Mer then show a warning.
  final bool storageAvailable;

  /// Replaces the start screen. For screenshots and tests.
  @visibleForTesting
  final Widget? home;

  @override
  State<ShelterApp> createState() => _ShelterAppState();
}

class _ShelterAppState extends State<ShelterApp> {
  late final _profile = ProfileController(widget.database);
  late final _model =
      ModelStatusController(widget.installer ?? GemmaService.instance);

  @override
  void initState() {
    super.initState();
    _model.refresh();
  }

  @override
  void dispose() {
    _profile.dispose();
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      profile: _profile,
      model: _model,
      libraryVersion: widget.libraryVersion,
      storageAvailable: widget.storageAvailable,
      child: MaterialApp(
        title: appTitle,
        debugShowCheckedModeBanner: false,
        // The app is Swedish only: this also makes Flutter's own texts
        // (tooltips, dialogs, date pickers) Swedish.
        locale: appLocale,
        supportedLocales: const [appLocale],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: buildShelterTheme(),
        home: widget.home ??
            ValueListenableBuilder<ShelterProfile>(
              valueListenable: _profile,
              builder: (context, profile, _) => profile.setupCompleted
                  ? const MainShell()
                  : const SetupFlow(),
            ),
      ),
    );
  }
}
