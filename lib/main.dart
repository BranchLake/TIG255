import 'dart:async';
import 'dart:io';

import 'package:flutter_edge_ai/flutter_edge_ai.dart' as edge;
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart'
    show LiteRtEmbedders;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'ai/analyzer.dart';
import 'agent/agent_analyzer.dart';
import 'agent/tools.dart';
import 'ai/ai_mode_settings.dart';
import 'ai/edge_ai_setup.dart';
import 'ai/gemma/edge_ai_runtime.dart';
import 'ai/gemma/gemma_engine.dart';
import 'ai/switching_analyzer.dart';
import 'ai/gemma_service.dart';
import 'ai/gemma_settings.dart';
import 'ai/model_installer.dart';
import 'ai/online_ai.dart';
import 'diagnostics/app_diagnostics.dart';
import 'diagnostics/diag_log.dart';
import 'equipment/equipment_controller.dart';
import 'equipment/equipment_pickers.dart';
import 'guide/step_list.dart';
import 'handover/handover.dart';
import 'library/library.dart';
import 'language.dart';
import 'platform_features.dart';
import 'retrieval/keyword_search.dart';
import 'storage/storage.dart';
import 'vision/embedder_foreground.dart';
import 'vision/embedder_install_runner.dart';
import 'vision/figure_index.dart';
import 'vision/own_photo_index.dart';
import 'vision/find_similar_images_tool.dart';
import 'vision/image_embedder.dart';
import 'ui/ask/chat_history.dart';
import 'ui/camera/camera_check_page.dart';
import 'ui/camera/camera_scope.dart';
import 'ui/handover/handover_scope.dart';
import 'ui/setup/setup_flow.dart';
import 'ui/shell/main_shell.dart';
import 'ui/state/app_scope.dart';
import 'ui/state/guide_controller.dart';
import 'ui/state/model_status.dart';
import 'ui/state/profile_controller.dart';
import 'ui/storage_error_app.dart';
import 'ui/theme.dart';

void main() {
  // Everything runs in one zone, so errors no one catches reach the
  // diagnostic log ("Felsökningslogg" under Mer).
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      final log = DiagLog.instance;
      installErrorHooks(log);
      await log.init();
      await LanguageSettings.instance.load();
      await OnlineAiSettings.instance.load();
      // Which online service has used up its daily limit (saved state).
      await QuotaTracker.instance.load();
      unawaited(logAppStart(log));
      runApp(await createApp());
    },
    (error, stack) => DiagLog.instance.error(
      'zon',
      'Ofångat fel',
      error: error,
      stack: stack,
    ),
  );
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
  Future<ShelterDatabase> Function() openDefault = ShelterDatabase.openDefault,
  ShelterDatabase Function() openInMemory = ShelterDatabase.openInMemory,
  ModelInstaller? installer,
  Future<LibraryRepository> Function() openLibrary =
      LibraryInstaller.openBundled,
  Future<StepList> Function() loadSteps = GuideContent.loadBundledSteps,
  Future<Directory> Function() equipmentDirectory = _equipmentDirectory,
  EquipmentPickers Function() equipmentPickers = PluginEquipmentPickers.new,
  Future<File> Function() figureCacheFile = _figureCacheFile,
}) async {
  // Not awaited: the support directory is only needed once Kamerakoll runs.
  final Future<File?> figureCache = figureCacheFile().then<File?>(
    (f) => f,
    onError: (Object e) {
      debugPrint('No cache file for Kamerakoll: $e');
      return null;
    },
  );
  // Loads in the background, so copying the library on the first launch
  // doesn't hold up the first frame. The Guide shows "Laddar guiden …".
  final guide = GuideContent.load(
    openLibrary: openLibrary,
    loadSteps: loadSteps,
  );
  Future<EquipmentController?> equipmentFor(ShelterDatabase db) async {
    try {
      final content = await guide;
      if (content == null) return null;
      return EquipmentController(
        media: db.media,
        documents: db.documents,
        pickers: equipmentPickers(),
        directory: await equipmentDirectory(),
        steps: [for (final s in content.steps.steps) StepOption(s.id, s.title, enTitle: s.titleEn)],
      );
    } catch (e) {
      debugPrint('Could not set up Utrustning: $e');
      return null;
    }
  }

  try {
    final db = await openDefault();
    return ShelterApp(
      database: db,
      installer: installer,
      loadingGuide: guide,
      loadingEquipment: equipmentFor(db),
      loadingFigureCache: figureCache,
      cameraPickers: equipmentPickers,
    );
  } catch (e) {
    debugPrint('Could not open the database file, using memory: $e');
  }
  try {
    final db = openInMemory();
    return ShelterApp(
      database: db,
      installer: installer,
      loadingGuide: guide,
      loadingEquipment: equipmentFor(db),
      loadingFigureCache: figureCache,
      cameraPickers: equipmentPickers,
      storageAvailable: false,
    );
  } catch (e) {
    debugPrint('Could not open any database: $e');
    return const StorageErrorApp();
  }
}

Future<Directory> _equipmentDirectory() async =>
    Directory('${(await getApplicationSupportDirectory()).path}/equipment');

Future<File> _figureCacheFile() async => File(
  '${(await getApplicationSupportDirectory()).path}/figure_vectors.json',
);

/// The real embedder, with the download of its model inside the app.
class InstallableEdgeAiEmbedder extends EdgeAiImageEmbedder
    implements InstallableEmbedder {
  static final _variant = LiteRtEmbedders.embeddinggemma2TextVision440m.generic;

  @override
  int get downloadBytes => _variant.model.sizeBytes;

  @override
  Future<bool> isSupported() async {
    if (!PlatformFeatures.localAi) return false;
    try {
      return _variant.backendsHere.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  // One download at a time, shared by every caller.
  static final _runner = EmbedderInstallRunner(_download);

  @override
  Future<void> install(void Function(int percent) onProgress) =>
      _runner.run(onProgress);

  static Future<void> _download(void Function(int percent) onProgress) async {
    await ensureEdgeAiInitialized();
    await enableForegroundDownloads();
    await edge.FlutterEdgeAi.installEmbedder()
        .fromCatalog(_variant)
        .withProgress(onProgress)
        .install();
  }
}

class ShelterApp extends StatefulWidget {
  const ShelterApp({
    super.key,
    required this.database,
    this.installer,
    this.guide,
    this.loadingGuide,
    this.equipment,
    this.loadingEquipment,
    this.libraryVersion,
    this.storageAvailable = true,
    this.home,
    this.analyzer,
    this.figureCacheFile,
    this.loadingFigureCache,
    this.cameraPickers,
    this.figureEmbedder,
  });

  /// Where Kamerakoll caches the figure vectors. Null (tests): no figure
  /// index, so Kamerakoll says "Stöds inte på den här enheten" and the
  /// agent has no image tool.
  final File? figureCacheFile;

  /// [figureCacheFile] while it is found, when that is null.
  final Future<File?>? loadingFigureCache;

  /// Photo pickers for Kamerakoll. Defaults to the plugin pickers.
  final EquipmentPickers Function()? cameraPickers;

  /// Makes the image model for the figure index. Defaults to
  /// [InstallableEdgeAiEmbedder]. For tests.
  @visibleForTesting
  final ImageEmbedder Function()? figureEmbedder;

  final ShelterDatabase database;

  /// The on-device model installer. Defaults to [GemmaService.instance].
  final ModelInstaller? installer;

  /// The step list and the library. Null when they couldn't be loaded:
  /// the Guide then shows an error state.
  final GuideContent? guide;

  /// The step list and the library while they load, when [guide] is null.
  /// Resolves to null when they couldn't be loaded.
  final Future<GuideContent?>? loadingGuide;

  /// The Utrustning controller. Null: Utrustning shows its empty state.
  final EquipmentController? equipment;

  /// The controller while it is made (it needs the step list), when
  /// [equipment] is null. Resolves to null when it can't be made.
  final Future<EquipmentController?>? loadingEquipment;

  /// Version of the bundled library, shown under Mer. Null takes it from
  /// the loaded guide; "–" when there is none.
  final String? libraryVersion;

  /// False when [database] is only in memory, so nothing survives a
  /// restart. The setup steps and Mer then show a warning.
  final bool storageAvailable;

  /// Replaces the start screen. For screenshots and tests.
  @visibleForTesting
  final Widget? home;

  /// Replaces the default (switching) analyzer. For tests and screenshots.
  @visibleForTesting
  final Analyzer? analyzer;

  @override
  State<ShelterApp> createState() => _ShelterAppState();
}

class _ShelterAppState extends State<ShelterApp> {
  late final _profile = ProfileController(widget.database);
  late final _model = ModelStatusController(
    widget.installer ?? GemmaService.instance,
  );
  late final _cameraPickers =
      (widget.cameraPickers ?? PluginEquipmentPickers.new)();
  File? _figureCache;
  FigureIndex? _figureIndex;
  LibraryRepository? _indexLibrary;

  OwnPhotoIndex? _ownIndex;
  FigureIndex? _ownIndexFor;

  /// The user's own photos, embedded with the same model and cached next to
  /// the figure vectors.
  OwnPhotoIndex? _ownPhotoIndex() {
    final index = _index();
    final cache = widget.figureCacheFile ?? _figureCache;
    if (index == null || cache == null) return null;
    if (!identical(index, _ownIndexFor)) {
      _ownIndexFor = index;
      _ownIndex = OwnPhotoIndex(
        embedder: index.embedder,
        cacheFile: File('${cache.path}.own'),
        source: EquipmentOwnPhotoSource(() => _equipment),
      );
    }
    return _ownIndex;
  }

  FigureIndex? _index() {
    final cache = widget.figureCacheFile ?? _figureCache;
    final content = _guide.content;
    if (cache == null || content == null) return null;
    if (!identical(content.library, _indexLibrary)) {
      _indexLibrary = content.library;
      _figureIndex = FigureIndex(
        source: LibraryFigureSource(content.library),
        embedder: (widget.figureEmbedder ?? InstallableEdgeAiEmbedder.new)(),
        cacheFile: cache,
        sectionsOfStep: (id) => content.steps.step(id)?.sourceIds.toSet() ?? {},
      );
      Future.microtask(() => _prepareFigures(_figureIndex!));
    }
    return _figureIndex;
  }

  /// If the image model is installed but the library figures have no
  /// vectors yet (the app closed during the build, or the library or model
  /// changed), builds them in the background. Kamerakoll shows the progress.
  Future<void> _prepareFigures(FigureIndex index) async {
    try {
      if (await index.isPrepared() || !await index.isAvailable()) return;
      await index.prepare();
    } catch (e) {
      debugPrint('Kamerakoll: bibliotekets bilder förbereddes inte: $e');
    }
  }

  late final _guide = GuideController(
    widget.database.progress,
    content: widget.guide,
    pending: widget.loadingGuide,
  );

  SwitchingAnalyzer? _defaultAnalyzer;
  LibraryRepository? _analyzerLibrary;

  /// The online AI (Gemini or Groq, see [OnlineAi]) when online, Gemma on
  /// the phone otherwise. Null without a library. Without a key for the
  /// online service the online side is unavailable.
  Analyzer? _analyzer() {
    if (widget.analyzer != null) return widget.analyzer;
    final library = _guide.content?.library;
    if (library == null) return null;
    // A fake installer (tests) and no online key: no engine can answer, and
    // the real Gemma runtime would only report "unsupported".
    if (widget.installer != null && !OnlineAi.hasKey) return null;
    if (!identical(library, _analyzerLibrary)) {
      _analyzerLibrary = library;
      _model.removeListener(_refreshAi);
      _defaultAnalyzer?.mode.removeListener(_logAiMode);
      _onlineChoice?.removeListener(_refreshAi);
      _defaultAnalyzer?.dispose();
      GemmaSettings.instance.load();
      AiModeSettings.instance.load();
      final retriever = KeywordSearch(library);
      final sections = RepositorySectionSource(library);
      final version = library.libraryVersion;
      final index = _index();
      // The tool reads the photo of the current request from the ledger.
      final extraTools = <AgentTool>[
        if (index != null) FindSimilarImagesTool(index),
      ];
      _defaultAnalyzer = SwitchingAnalyzer(
        online: AgentAnalyzer(
          engine: OnlineAi.engine(),
          retriever: retriever,
          sections: sections,
          libraryVersion: version,
          extraTools: extraTools,
        ),
        onDevice: AgentAnalyzer(
          engine: GemmaEngine(EdgeAiGemmaRuntime()),
          retriever: retriever,
          sections: sections,
          libraryVersion: version,
          extraTools: extraTools,
          maxRounds: AgentAnalyzer.onDeviceMaxRounds,
          contextTokens: () => GemmaSettings.instance.contextTokens,
        ),
        probe: ConnectivityNetworkProbe(
          reachabilityUri: OnlineAi.reachabilityUri,
        ),
        settings: AiModeSettings.instance,
      )..start();
      _defaultAnalyzer!.mode.addListener(_logAiMode);
      _model.addListener(_refreshAi);
      // Mer → Online-AI (Gemini or Groq) changes which keys count.
      _onlineChoice = OnlineAiSettings.instance.choice
        ..addListener(_refreshAi);
    }
    return _defaultAnalyzer;
  }

  /// Logs which AI answers, and what the user chose.
  void _logAiMode() {
    final s = _defaultAnalyzer;
    if (s == null) return;
    DiagLog.instance.info(
      'ai',
      'AI-läge: ${s.mode.value.name} (val: ${s.preference.value.name})',
    );
  }

  ModelPhase? _loggedPhase;

  /// Logs each new phase of the on-device model, with the error if any.
  void _logModel() {
    final s = _model.value;
    if (s.phase == _loggedPhase) return;
    _loggedPhase = s.phase;
    if (s.phase == ModelPhase.failed) {
      DiagLog.instance.error(
        'modell',
        'Gemma-modellen: failed (${s.problem?.name ?? '–'})',
        error: s.error,
      );
    } else {
      DiagLog.instance.info('modell', 'Gemma-modellen: ${s.phase.name}');
    }
  }

  /// The app's state in the summary at the top of the shared log.
  void _registerDiagnostics() {
    final log = DiagLog.instance;
    log.setSummary('AI-läge', () {
      // The saved choice (the AI chip's picker), and who answers now.
      final s = _defaultAnalyzer;
      if (s != null) {
        return 'val ${s.preference.value.name} (sparat), '
            'nu ${s.mode.value.name}';
      }
      final saved = AiModeSettings.instance.preference.value.name;
      return widget.analyzer == null
          ? 'val $saved (sparat), ingen AI-motor'
          : 'val $saved (sparat), testmotor';
    });
    log.setSummary('Online-tjänst', () {
      // Mer → Online-tjänst: which service answers online.
      final online = OnlineAiSettings.instance;
      final choice = online.choice.value;
      final stale = online.staleChoice;
      return '${choice.name} (${OnlineAiSettings.label(choice)})'
          '${stale == null ? '' : ', saknar nyckel'}';
    });
    log.setSummary('AI-motorer', () async {
      final status = _model.value;
      final gemma = StringBuffer('Gemma ${status.phase.name}');
      if (status.problem != null) gemma.write(' (${status.problem!.name})');
      if (!_model.installer.isSupportedHere) gemma.write(', stöds inte här');
      final online = OnlineAiSettings.instance;
      final gemini = online.hasGemini
          ? 'Gemini med nyckel'
          : 'Gemini utan nyckel';
      final groq = online.hasGroq ? 'Groq med nyckel' : 'Groq utan nyckel';
      bool embedder;
      try {
        embedder = await InstallableEdgeAiEmbedder().isSupported();
      } catch (_) {
        embedder = false;
      }
      return '$gemma; $gemini; $groq; bildmodell '
          '${embedder ? 'stöds' : 'stöds inte'}';
    });
    log.setSummary('Senaste modellfel', () {
      final e = _model.value.error;
      return e == null ? null : '${e.runtimeType}: $e';
    });
    log.setSummary(
      'Biblioteksversion',
      () =>
          widget.libraryVersion ??
          _guide.content?.library.libraryVersion ??
          '–',
    );
    log.setSummary(
      'Databas',
      () => widget.storageAvailable ? 'sparas på telefonen' : 'bara i minnet',
    );
  }

  static const _summaryLabels = [
    'AI-läge',
    'Online-tjänst',
    'AI-motorer',
    'Senaste modellfel',
    'Biblioteksversion',
    'Databas',
  ];

  /// The online choice [_defaultAnalyzer] listens to.
  ValueNotifier<OnlineAiChoice>? _onlineChoice;

  /// The model may have been downloaded, or the online AI changed: let the
  /// chip notice.
  void _refreshAi() => _defaultAnalyzer?.refresh();

  late EquipmentController? _equipment = widget.equipment;

  @override
  void initState() {
    super.initState();
    _registerDiagnostics();
    _model.addListener(_logModel);
    // Already done in main(); here for tests that build the app directly.
    OnlineAiSettings.instance.load();
    LanguageSettings.instance.language.addListener(_languageChanged);
    _model.refresh();
    // Early, so the chip and the picker show the saved AI choice from the
    // start, before the library (and the analyzer) is ready.
    AiModeSettings.instance.load();
    widget.loadingFigureCache?.then((f) {
      if (mounted && f != null) {
        // The analyzer is made on the next build and picks the index up.
        _analyzerLibrary = null;
        setState(() => _figureCache = f);
      }
    });
    if (_equipment == null) {
      widget.loadingEquipment?.then((c) {
        if (!mounted) {
          c?.dispose();
        } else if (c != null) {
          setState(() => _equipment = c);
        }
      }, onError: (Object e) => debugPrint('Utrustning: $e'));
    }
  }

  /// A new language: the new locale for Flutter's own texts, and every
  /// widget rebuilt for the app's own texts, on the screen the user is on.
  void _languageChanged() {
    if (!mounted) return;
    setState(() {});
    rebuildAllWidgets();
  }

  @override
  void dispose() {
    for (final label in _summaryLabels) {
      DiagLog.instance.removeSummary(label);
    }
    LanguageSettings.instance.language.removeListener(_languageChanged);
    _profile.dispose();
    _model.removeListener(_logModel);
    _model.removeListener(_refreshAi);
    _onlineChoice?.removeListener(_refreshAi);
    _defaultAnalyzer?.dispose();
    _model.dispose();
    _guide.dispose();
    if (widget.equipment == null) _equipment?.dispose();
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
    final app = _appScope(context);
    final content = _guide.content;
    final version = widget.libraryVersion ?? content?.library.libraryVersion;
    if (content == null || version == null) return app;
    return HandoverScope(
      service: _handover(content, version),
      onApplied: (p) {
        _profile.value = p;
        _guide.reload();
      },
      child: app,
    );
  }

  HandoverService? _handoverService;

  HandoverService _handover(GuideContent content, String version) {
    final old = _handoverService;
    if (old != null &&
        identical(old.stepList, content.steps) &&
        old.libraryVersion == version) {
      return old;
    }
    return _handoverService = HandoverService(
      database: widget.database,
      stepList: content.steps,
      libraryVersion: version,
    );
  }

  Widget _appScope(BuildContext context) {
    final analyzer = _analyzer();
    final library = _guide.content?.library;
    return CameraScope(
      index: _index(),
      ownPhotos: _ownPhotoIndex(),
      pickers: _cameraPickers,
      library: library,
      child: _appShell(context, analyzer),
    );
  }

  Widget _appShell(BuildContext context, Analyzer? analyzer) {
    return AppScope(
      profile: _profile,
      model: _model,
      guide: _guide,
      libraryVersion:
          widget.libraryVersion ?? _guide.content?.library.libraryVersion,
      storageAvailable: widget.storageAvailable,
      analyzer: analyzer,
      switching: analyzer is SwitchingAnalyzer ? analyzer : null,
      equipment: _equipment,
      child: ChatHistoryScope(
        store: widget.database.chats,
        child: MaterialApp(
          title: appTitle,
          debugShowCheckedModeBanner: false,
          // The language chosen in the app (Swedish by default), never the
          // phone's: this also sets Flutter's own texts (tooltips, dialogs,
          // date pickers).
          locale: appLocale,
          supportedLocales: appLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: buildShelterTheme(),
          home:
              widget.home ??
              ValueListenableBuilder<ShelterProfile>(
                valueListenable: _profile,
                builder: (context, profile, _) => profile.setupCompleted
                    ? const MainShell()
                    : const SetupFlow(),
              ),
        ),
      ),
    );
  }
}
