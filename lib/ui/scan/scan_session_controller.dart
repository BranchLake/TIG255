import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../diagnostics/diag_log.dart';
import '../../equipment/equipment_controller.dart';
import '../../equipment/scan_frame_saver.dart';
import '../../language.dart';
import '../../vision/figure_index.dart';
import '../../vision/own_photo_index.dart';
import '../../vision/scan/equipment_catalog.dart';
import '../../vision/scan/frame_quality.dart' show FrameRejection;
import '../../vision/scan/scan_frame.dart' as engine;
import '../../vision/scan/scan_session.dart' as engine;
import '../camera/camera_check_page.dart' show InstallableEmbedder;
import '../camera/camera_scope.dart';
import '../state/app_scope.dart';
import '../state/model_status.dart' show classifyModelError, ModelProblem;
import 'scan_camera_view.dart';
import 'scan_frame.dart' as ui;
import 'scan_page.dart';
import 'scan_view_state.dart';

/// Opens "Skanna skyddsrummet" with the live camera, Kamerakoll's figure
/// index and the user's photos from [CameraScope], and saving to
/// [equipment] (by default the one in [AppScope]). The Guide card and the
/// "Skanna" button in Dokument both come here.
Future<void> openScanPage(
  BuildContext context, {
  EquipmentController? equipment,
}) {
  final scope = context.getInheritedWidgetOfExactType<CameraScope>();
  final docs =
      equipment ?? context.getInheritedWidgetOfExactType<AppScope>()?.equipment;
  final camera = ScanCamera();
  final controller = ScanSessionController(
    camera: ScanCameraControls.of(camera),
    figures: scope?.index,
    ownPhotos: scope?.ownPhotos,
    saveFrames: docs == null ? null : ScanFrameSaver(docs).saveScan,
  );
  return Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => ScanPage(
      controller: controller,
      preview: (_) => ScanCameraView(camera: camera),
    ),
  ));
}

/// What the controller needs from the live camera. [ScanCameraControls.of]
/// wraps a [ScanCamera]; tests pass a fake.
abstract interface class ScanCameraControls {
  /// A [ScanCamera]'s controls.
  factory ScanCameraControls.of(ScanCamera camera) = _ScanCameraControls;

  /// Asks for the permission and opens the camera. Throws a
  /// [ScanCameraException]. Does nothing when it is already open.
  Future<void> open();

  /// Raw frames while [startFrames] is in effect.
  Stream<ui.ScanFrame> get frames;
  Future<void> startFrames();
  Future<void> stopFrames();

  /// Returns whether the torch is on afterwards.
  Future<bool> setTorch(bool on);

  /// Releases the camera (and turns the torch off); [open] opens it again.
  Future<void> close();
  void dispose();
}

class _ScanCameraControls implements ScanCameraControls {
  _ScanCameraControls(this.camera);

  final ScanCamera camera;

  @override
  Future<void> open() => camera.open();
  @override
  Stream<ui.ScanFrame> get frames => camera.frames;
  @override
  Future<void> startFrames() => camera.startFrames();
  @override
  Future<void> stopFrames() => camera.stopFrames();
  @override
  Future<bool> setTorch(bool on) => camera.setTorch(on);
  @override
  Future<void> close() => camera.close();
  @override
  void dispose() => camera.dispose();
}

/// Saves the scan's best frames: [ScanFrameSaver.saveScan] in the app.
typedef ScanFramesSaver = Future<ScanSaveResult> Function(
    List<ScanFrameToSave> frames);

/// The camera's frame as the engine's: CameraX NV21 is one plane (the Y
/// rows, then the V/U rows); three planes are YUV_420_888.
engine.ScanFrame toEngineFrame(ui.ScanFrame frame) => engine.ScanFrame(
      width: frame.width,
      height: frame.height,
      format: frame.planes.length >= 3
          ? engine.FramePixelFormat.yuv420
          : engine.FramePixelFormat.nv21,
      planes: [
        for (final p in frame.planes)
          engine.FramePlane(
            bytes: p.bytes,
            bytesPerRow: p.bytesPerRow,
            bytesPerPixel: p.bytesPerPixel ?? 1,
          ),
      ],
      rotation: frame.rotationDegrees,
    );

class _CameraFrames implements engine.FrameSource {
  _CameraFrames(this.camera);

  final ScanCameraControls camera;

  @override
  Stream<engine.ScanFrame> frames() => camera.frames.map(toEngineFrame);
}

/// The definite form of each item, for the coaching hint ("Visa filtret
/// och luftintaget").
const _definite = <String, (String, String)>{
  'skyddsdorr': ('skyddsrumsdörren', 'the shelter door'),
  'tatningslister': ('tätningslisterna och tröskeln',
      'the sealing strips and the threshold'),
  'gastat-dorr': ('den gastäta dörren', 'the gas-tight door'),
  'luftsluss': ('luftslussen', 'the air lock'),
  'luckor': ('skyddsluckan eller den gastäta luckan',
      'the blast hatch or the gas-tight hatch'),
  'vaggelement': ('det skjutbara väggelementet', 'the sliding wall element'),
  'reservutgang': ('reservutgången', 'the emergency exit'),
  'pelare': ('den monterbara pelaren', 'the removable column'),
  'ventilationsaggregat': ('ventilationsaggregatet', 'the ventilation unit'),
  'filter': ('filtret', 'the filter'),
  'ventilationskanal': ('tilluftskanalen eller frånluftskanalen',
      'the supply or exhaust air duct'),
  'skyddsplat': ('genomföringen med skyddsplåt',
      'the duct opening with its protective plate'),
  'overtrycksventil': ('övertrycksventilen', 'the overpressure valve'),
  'overtrycksmatare': ('övertrycksmätaren', 'the overpressure gauge'),
  'luftintag': ('luftintaget', 'the air intake'),
  'stotvagsventil': ('stötvågsventilen', 'the blast valve'),
  'golvbrunn': ('golvbrunnen', 'the floor drain'),
  'toalett': ('toalettutrymmet', 'the toilet space'),
  'vattenkarl': ('vattenkärlen', 'the water containers'),
  'verktyg': ('verktygen', 'the tools'),
  'forrad': ('skyddsrumsförrådet', 'the shelter storage'),
  'skyltning': ('skyddsrumsskylten', 'the shelter sign'),
};

String _definiteName(ScanItem item) {
  final d = _definite[item.id];
  return d == null ? item.name.toLowerCase() : tr(d.$1, d.$2);
}

/// "Visa filtret och luftintaget": the first one or two items not found
/// yet, those with a guide step first. Null when everything is found.
String? missingItemsHint(List<ScanItem> catalog, Set<String> found) {
  final missing = [
    for (final i in catalog)
      if (!found.contains(i.id) && i.stepIds.isNotEmpty) i,
    for (final i in catalog)
      if (!found.contains(i.id) && i.stepIds.isEmpty) i,
  ];
  if (missing.isEmpty) return null;
  final first = _definiteName(missing.first);
  final and = tr(' och ', ' and ');
  final second = missing.length > 1 ? _definiteName(missing[1]) : null;
  // A name that already has "och" reads badly in a pair: show it alone.
  final names = second == null || first.contains(and) || second.contains(and)
      ? first
      : '$first$and$second';
  return tr('Visa $names', 'Show $names');
}

/// The scan page's controller in the app: the live [camera] feeds a
/// [engine.ScanSession] over Kamerakoll's figure index, and the engine's
/// state becomes the [ScanViewState] the page shows.
///
/// - The image model and the library figures are set up the way Kamerakoll
///   does it, with the same [FigureIndex] and the same download.
/// - Whenever a scan ends, the best frames of the found items are saved to
///   Dokument, once per scan, in the background: on [stop], when the scan
///   fails, when the app goes to the background (the scan stops there) and
///   when the page closes mid-scan. No video is stored.
/// - It never ticks a step and never calls anything approved or safe: the
///   guesses are a similarity ("Likhet 72 %"), not a probability.
class ScanSessionController with WidgetsBindingObserver
    implements ScanController {
  ScanSessionController({
    required this.camera,
    required this.figures,
    this.ownPhotos,
    this.saveFrames,
    this.catalog = equipmentCatalog,
    this.encode,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    WidgetsBinding.instance.addObserver(this);
    // Before the camera is asked for: a phone that can't run the scan
    // says so at once, instead of after "Tillåt kameran".
    if (figures == null) {
      _state.value = ScanViewState(
          phase: ScanPhase.unsupported, message: unsupportedText);
    } else {
      unawaited(_checkSupport());
    }
  }

  final ScanCameraControls camera;

  /// Kamerakoll's figure index. Null: the scan is not supported here.
  final FigureIndex? figures;

  /// The user's own photos (never the scan's own photos).
  final OwnPhotoIndex? ownPhotos;

  /// Null: there is nowhere to save, and the summary says so.
  final ScanFramesSaver? saveFrames;
  final List<ScanItem> catalog;

  /// Encodes a frame for the embedder. Null: in an isolate, as the engine
  /// does by default. Tests pass a fake.
  final engine.FrameEncoder? encode;
  final DateTime Function() _clock;

  final _state = ValueNotifier(const ScanViewState());

  @override
  ValueListenable<ScanViewState> get state => _state;

  engine.ScanSession? _session;
  engine.ScanSession? _savedFor;
  bool _disposed = false;
  bool _settingUp = false;

  /// The figure records, for the thumbnails.
  Future<List<FigureRecord>>? _records;

  /// Thumbnails by figure id; null when one could not be loaded.
  final _thumbs = <String, Uint8List?>{};

  /// The save of the last scan, for tests.
  @visibleForTesting
  Future<void>? saving;

  void _emit(ScanViewState s) {
    if (!_disposed) _state.value = s;
  }

  ScanViewState get _now => _state.value;

  static String get unsupportedText => tr(
      'Skanningen stöds inte på den här enheten.',
      'The scan is not supported on this device.');

  static String _installFailedText(ModelProblem p) => switch (p) {
        ModelProblem.noInternet => tr(
            'Ingen internetanslutning. Anslut till wifi och försök igen.',
            'No internet connection. Connect to wifi and try again.'),
        ModelProblem.noSpace => tr(
            'Det finns för lite ledigt utrymme på telefonen. Frigör lagring '
                'och försök igen.',
            'There is too little free space on the phone. Free up storage '
                'and try again.'),
        ModelProblem.interrupted => tr('Nedladdningen avbröts. Försök igen.',
            'The download was interrupted. Try again.'),
        _ => tr('Nedladdningen misslyckades. Försök igen.',
            'The download failed. Try again.'),
      };

  /// Whether the model is here, or can be downloaded to this phone.
  Future<bool> _supported(FigureIndex index) async {
    try {
      if (await index.isAvailable()) return true;
    } catch (_) {}
    final e = index.embedder;
    try {
      return e is InstallableEmbedder &&
          await (e as InstallableEmbedder).isSupported();
    } catch (_) {
      return false;
    }
  }

  Future<void> _checkSupport() async {
    final index = figures;
    if (index == null || await _supported(index)) return;
    if (_now.phase == ScanPhase.needsPermission) _unsupported();
  }

  void _unsupported() => _emit(
      ScanViewState(phase: ScanPhase.unsupported, message: unsupportedText));

  /// "För mörkt" when the torch is already on.
  static String get tooDarkWithTorchText => tr(
      'För mörkt. Gå närmare eller rikta mot ljuset.',
      'Too dark. Move closer or aim at the light.');

  void _error(String message) =>
      _emit(ScanViewState(phase: ScanPhase.error, message: message));

  /// Opens the camera. On failure it shows why and returns false.
  Future<bool> _openCamera() async {
    try {
      await camera.open();
      return true;
    } on ScanCameraException catch (e) {
      DiagLog.instance.warn('Skanna', 'camera: $e');
      switch (e.problem) {
        case ScanCameraProblem.permissionDenied:
          _emit(const ScanViewState(phase: ScanPhase.permissionDenied));
        case ScanCameraProblem.noCamera:
          _error(tr('Telefonen har ingen kamera som appen kan använda.',
              'The phone has no camera the app can use.'));
        case ScanCameraProblem.failed:
          _error(tr('Kameran kunde inte öppnas. Försök igen.',
              'The camera could not be opened. Try again.'));
      }
    } catch (e) {
      DiagLog.instance.warn('Skanna', 'camera: $e');
      _error(tr('Kameran kunde inte öppnas. Försök igen.',
          'The camera could not be opened. Try again.'));
    }
    return false;
  }

  @override
  Future<void> requestPermission() async {
    if (_disposed || _settingUp) return;
    _settingUp = true;
    try {
      final index = figures;
      if (index == null) return _unsupported();
      if (!await _supported(index)) return _unsupported();
      var available = false;
      try {
        available = await index.isAvailable();
      } catch (_) {}
      // The permission first, so the user is asked before any download.
      if (!await _openCamera()) return;
      if (!available) {
        // No camera while the model downloads.
        await camera.close();
        _emit(ScanViewState(
          phase: ScanPhase.needsModel,
          downloadBytes: (index.embedder as InstallableEmbedder).downloadBytes,
        ));
        return;
      }
      await _prepare(index);
    } finally {
      _settingUp = false;
    }
  }

  @override
  Future<void> installModel() async {
    final index = figures;
    if (_disposed || index == null || _now.phase == ScanPhase.installing) {
      return;
    }
    final e = index.embedder;
    if (e is! InstallableEmbedder) return _unsupported();
    final bytes = (e as InstallableEmbedder).downloadBytes;
    _emit(ScanViewState(phase: ScanPhase.installing, downloadBytes: bytes));
    var problem = ModelProblem.other;
    try {
      await (e as InstallableEmbedder).install((p) {
        if (_now.phase == ScanPhase.installing) {
          _emit(_now.copyWith(progress: p.clamp(0, 100)));
        }
      });
      if (await index.isAvailable()) return await _prepare(index);
      DiagLog.instance.warn('Skanna', 'model downloaded, but it does not load');
    } catch (err, stack) {
      DiagLog.instance
          .error('Skanna', 'model download failed', error: err, stack: stack);
      problem = classifyModelError(err);
    }
    _emit(ScanViewState(
      phase: ScanPhase.needsModel,
      downloadBytes: bytes,
      message: _installFailedText(problem),
    ));
  }

  /// Embeds the library figures once (shared with Kamerakoll and its
  /// cache), then opens the camera.
  Future<void> _prepare(FigureIndex index) async {
    var prepared = false;
    try {
      prepared = await index.isPrepared();
    } catch (_) {}
    if (!prepared) {
      void progress() {
        final p = index.progress.value;
        if (p != null && p.total > 0 && _now.phase == ScanPhase.preparing) {
          _emit(_now.copyWith(progress: p.done * 100 ~/ p.total));
        }
      }

      _emit(const ScanViewState(phase: ScanPhase.preparing));
      index.progress.addListener(progress);
      try {
        await index.prepare();
      } catch (e) {
        DiagLog.instance.warn('Skanna', 'figures not prepared: $e');
        return _error(tr('Bibliotekets bilder kunde inte förberedas. Försök '
            'igen.', 'The library pictures could not be prepared. Try again.'));
      } finally {
        index.progress.removeListener(progress);
      }
    }
    if (!await _openCamera()) return;
    _emit(ScanViewState(
      phase: ScanPhase.ready,
      coverage: _coverage(const {}),
    ));
  }

  @override
  Future<void> start() async {
    final index = figures;
    final phase = _now.phase;
    if (_disposed ||
        index == null ||
        (phase != ScanPhase.ready && phase != ScanPhase.stopped)) {
      return;
    }
    if (!await _openCamera()) return;
    final old = _session;
    _session = null;
    old?.state.removeListener(_onEngine);
    await old?.dispose();
    if (_disposed) return;
    final session = engine.ScanSession(
      source: _CameraFrames(camera),
      figures: index,
      ownPhotos: ownPhotos,
      catalog: catalog,
      encode: encode,
    );
    _session = session;
    _emit(ScanViewState(
      phase: ScanPhase.scanning,
      torchOn: phase == ScanPhase.ready && _now.torchOn,
      coverage: _coverage(const {}),
      coaching: missingItemsHint(catalog, const {}),
    ));
    session.state.addListener(_onEngine);
    session.start();
    try {
      await camera.startFrames();
    } catch (e) {
      DiagLog.instance.warn('Skanna', 'frames did not start: $e');
      await _stopSession(session);
      _error(tr('Kameran kunde inte börja filma. Försök igen.',
          'The camera could not start filming. Try again.'));
    }
  }

  Future<void> _stopSession(engine.ScanSession session) async {
    session.state.removeListener(_onEngine);
    try {
      await camera.stopFrames();
    } catch (_) {}
    await session.stop();
  }

  @override
  Future<void> stop() async {
    final session = _session;
    if (_disposed || session == null || _now.phase != ScanPhase.scanning) {
      return;
    }
    await _stopSession(session);
    // The summary has no preview: release the camera (and the torch).
    unawaited(camera.close().catchError((Object _) {}));
    final result = session.state.value;
    final found = result.coverage.keys.toSet();
    final frames = framesToSave(result);
    _emit(ScanViewState(
      phase: ScanPhase.stopped,
      coverage: _coverage(found),
      summary: frames.isEmpty
          ? tr('Inget hittades, så inga bilder sparades.',
              'Nothing was found, so no pictures were saved.')
          : saveFrames == null
              ? tr('Bilderna kunde inte sparas: Dokument är inte tillgängligt.',
                  'The pictures could not be saved: Documents is not '
                      'available.')
              : tr('Sparar bilder i Dokument …',
                  'Saving pictures in Documents …'),
    ));
    final save = _saveOnce(session, frames);
    if (save == null) return;
    saving = save.then((r) {
      if (!_disposed && _now.phase == ScanPhase.stopped) {
        _emit(_now.copyWith(summary: saveSummary(r)));
      }
    });
  }

  /// Saves [frames] of [session] in the background, unless that scan was
  /// saved already or there is nothing (or nowhere) to save.
  Future<ScanSaveResult>? _saveOnce(
      engine.ScanSession session, List<ScanFrameToSave> frames) {
    if (identical(_savedFor, session)) return null;
    _savedFor = session;
    if (saveFrames == null || frames.isEmpty) return null;
    return _save(frames);
  }

  /// The best frames of the found items, as the saver takes them.
  List<ScanFrameToSave> framesToSave(engine.ScanState s) {
    final at = _clock();
    return [
      for (final MapEntry(key: id, value: found) in s.coverage.entries)
        for (final shot in s.bestFrames[id] ?? const <engine.ScanShot>[])
          ScanFrameToSave(
            itemId: found.item.id,
            itemLabel: found.item.svName,
            stepIds: found.item.stepIds,
            bytes: shot.frame.bytes,
            score: shot.score,
            capturedAt: at,
          ),
    ];
  }

  /// Never throws: a failure becomes an error in the result.
  Future<ScanSaveResult> _save(List<ScanFrameToSave> frames) async {
    ScanSaveResult result;
    try {
      result = await saveFrames!(frames);
    } catch (e) {
      result = ScanSaveResult(errors: [
        ScanSaveError(
            itemId: '',
            message: tr('Det gick inte att spara bilderna från skanningen.',
                'The pictures from the scan could not be saved.')),
      ]);
    }
    if (result.errors.isNotEmpty) {
      DiagLog.instance.warn('Skanna', 'save: ${result.errors}');
    }
    return result;
  }

  /// "3 bilder sparade i Dokument", and what could not be saved.
  static String saveSummary(ScanSaveResult r) {
    final failed = r.errors.length;
    if (r.saved == 0 && failed > 0) {
      return tr('Bilderna kunde inte sparas i Dokument.',
          'The pictures could not be saved in Documents.');
    }
    if (r.saved == 0 && r.skipped > 0) {
      return tr('Dokument har redan bättre bilder av det som hittades.',
          'Documents already has better pictures of what was found.');
    }
    final saved = r.saved == 1
        ? tr('1 bild sparad i Dokument.', '1 picture saved in Documents.')
        : tr('${r.saved} bilder sparade i Dokument.',
            '${r.saved} pictures saved in Documents.');
    final notSaved = failed == 0
        ? ''
        : failed == 1
            ? tr(' 1 bild kunde inte sparas.', ' 1 picture could not be saved.')
            : tr(' $failed bilder kunde inte sparas.',
                ' $failed pictures could not be saved.');
    return '$saved$notSaved';
  }

  List<ScanCoverageItem> _coverage(Set<String> found) => [
        for (final item in catalog)
          ScanCoverageItem(itemName: item.name, found: found.contains(item.id)),
      ];

  void _onEngine() {
    final session = _session;
    if (_disposed || session == null || _now.phase != ScanPhase.scanning) {
      return;
    }
    final s = session.state.value;
    if (s.status == engine.ScanStatus.failed) {
      session.state.removeListener(_onEngine);
      unawaited(camera.stopFrames().catchError((Object _) {}));
      final message = s.error ??
          tr('Skanningen misslyckades. Försök igen.',
              'The scan failed. Try again.');
      _error(message);
      // What was found before the failure is saved all the same.
      final save = _saveOnce(session, framesToSave(s));
      if (save != null) {
        saving = save.then((r) {
          if (!_disposed && _now.phase == ScanPhase.error) {
            _emit(_now.copyWith(message: '$message ${saveSummary(r)}'));
          }
        });
      }
      return;
    }
    final c = s.counts;
    final inFlight = c.received -
        c.droppedBusy -
        c.tooDark -
        c.blurry -
        c.duplicate -
        c.embedded -
        c.failed;
    final found = s.coverage.keys.toSet();
    _emit(ScanViewState(
      phase: ScanPhase.scanning,
      torchOn: _now.torchOn,
      top3: [
        for (final g in s.top3.take(3))
          ScanGuess(
            itemName: g.item.name,
            percent: g.percent,
            figureThumb: _thumb(g.evidence.figureId),
          ),
      ],
      coverage: _coverage(found),
      coaching: s.error ??
          _rejectionHint(s.lastRejection) ??
          missingItemsHint(catalog, found),
      checking: s.isRunning && inFlight > 0,
    ));
  }

  /// The engine's hint for a rejected frame, except "Tänd ficklampan" when
  /// the torch is already on.
  String? _rejectionHint(FrameRejection? r) =>
      r == FrameRejection.tooDark && _now.torchOn
          ? tooDarkWithTorchText
          : r?.label;

  /// The library figure [figureId], loaded once; redraws when it arrives.
  Uint8List? _thumb(String? figureId) {
    final index = figures;
    if (figureId == null || index == null) return null;
    if (_thumbs.containsKey(figureId)) return _thumbs[figureId];
    _thumbs[figureId] = null;
    unawaited(() async {
      try {
        final records = await (_records ??= index.source.figures());
        final r = records.where((r) => r.id == figureId).firstOrNull;
        if (r == null) return;
        _thumbs[figureId] = await index.source.imageBytes(r);
        _onEngine();
      } catch (e) {
        debugPrint('Skanna: figure $figureId not loaded: $e');
      }
    }());
    return null;
  }

  @override
  Future<void> toggleTorch() async {
    if (_disposed) return;
    final want = !_now.torchOn;
    var on = false;
    try {
      on = await camera.setTorch(want);
    } catch (_) {}
    _emit(_now.copyWith(
      torchOn: on,
      coaching: want && !on
          ? tr('Ficklampan gick inte att tända.',
              'The torch could not be turned on.')
          : null,
    ));
  }

  /// The app going to the background ends the scan, as "Stoppa" does:
  /// the camera is released there anyway, and the app may be closed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(stop());
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    WidgetsBinding.instance.removeObserver(this);
    final session = _session;
    _session = null;
    if (session != null) {
      session.state.removeListener(_onEngine);
      // Leaving mid-scan: save what was found so far. The page is gone, so
      // the result goes to the log.
      if (_now.phase == ScanPhase.scanning) {
        final save = _saveOnce(session, framesToSave(session.state.value));
        saving = save?.then((r) => DiagLog.instance
            .info('Skanna', 'saved after leaving the scan: $r'));
      }
      unawaited(session.dispose());
    }
    _disposed = true;
    camera.dispose();
    _state.dispose();
  }
}
