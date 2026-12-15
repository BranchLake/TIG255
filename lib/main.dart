import 'package:material_ui/material_ui.dart';

import 'ai/gemma_service.dart';
import 'ai/model_installer.dart';
import 'guide/step_list.dart';
import 'library/library.dart';
import 'storage/storage.dart';
import 'ui/setup/setup_flow.dart';
import 'ui/shell/main_shell.dart';
import 'ui/state/app_scope.dart';
import 'ui/state/guide_controller.dart';
import 'ui/state/model_status.dart';
import 'ui/state/profile_controller.dart';
import 'ui/storage_error_app.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(await createApp());
}

/// Opens the database and the library, and returns the app to run. Never
/// throws:
///
/// - If the library or the step list can't be loaded, the app still runs;
///   the Guide shows an error state and Mer shows "–" as library version.
/// - If the database file can't be opened, the app runs on an in-memory
///   database and warns that nothing is saved ([ShelterApp.storageAvailable]).
/// - If even that fails (e.g. SQLite itself can't load), it returns a
///   Swedish error screen instead of crashing.
Future<Widget> createApp({
  Future<ShelterDatabase> Function() openDefault =
      ShelterDatabase.openDefault,
  ShelterDatabase Function() openInMemory = ShelterDatabase.openInMemory,
  ModelInstaller? installer,
  Future<LibraryRepository> Function() openLibrary =
      LibraryInstaller.openBundled,
  Future<StepList> Function() loadSteps = GuideContent.loadBundledSteps,
}) async {
  // Loads in the background, so copying the library on the first launch
  // doesn't hold up the first frame. The Guide shows "Laddar guiden …".
  final guide =
      GuideContent.load(openLibrary: openLibrary, loadSteps: loadSteps);
  try {
    return ShelterApp(
      database: await openDefault(),
      installer: installer,
      loadingGuide: guide,
    );
  } catch (e) {
    debugPrint('Could not open the database file, using memory: $e');
  }
  try {
    return ShelterApp(
      database: openInMemory(),
      installer: installer,
      loadingGuide: guide,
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
    this.guide,
    this.loadingGuide,
    this.libraryVersion,
    this.storageAvailable = true,
    this.home,
  });

  final ShelterDatabase database;

  /// The on-device model installer. Defaults to [GemmaService.instance].
  final ModelInstaller? installer;

  /// The step list and the library. Null when they couldn't be loaded:
  /// the Guide then shows an error state.
  final GuideContent? guide;

  /// The step list and the library while they load, when [guide] is null.
  /// Resolves to null when they couldn't be loaded.
  final Future<GuideContent?>? loadingGuide;

  /// Version of the bundled library, shown under Mer. Null takes it from
  /// the loaded guide; "–" when there is none.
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
  late final _guide = GuideController(
    widget.database.progress,
    content: widget.guide,
    pending: widget.loadingGuide,
  );

  @override
  void initState() {
    super.initState();
    _model.refresh();
  }

  @override
  void dispose() {
    _profile.dispose();
    _model.dispose();
    _guide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _guide,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    return AppScope(
      profile: _profile,
      model: _model,
      guide: _guide,
      libraryVersion:
          widget.libraryVersion ?? _guide.content?.library.libraryVersion,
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
