import 'package:flutter/foundation.dart';

/// Where "Skanna skyddsrummet" is. The page renders one screen per phase.
enum ScanPhase {
  /// The camera has not been asked for yet.
  needsPermission,

  /// The user said no to the camera.
  permissionDenied,

  /// The scan can't run on this phone (no image model for it). Nothing to
  /// retry: the page explains and offers a way back.
  unsupported,

  /// The image model is not on the phone yet.
  needsModel,

  /// The image model is being downloaded ([ScanViewState.progress]).
  installing,

  /// The library figures are being prepared ([ScanViewState.progress]).
  preparing,

  /// The camera is open; the user has not started.
  ready,

  /// Filming and matching frames.
  scanning,

  /// The user stopped; the page shows the summary.
  stopped,

  /// Something failed ([ScanViewState.message] says what).
  error,
}

/// One of the top guesses for the current frames.
@immutable
class ScanGuess {
  const ScanGuess({
    required this.itemName,
    required this.percent,
    this.figureThumb,
  });

  /// The equipment's name, already in the app's language.
  final String itemName;

  /// Similarity, 0 to 100. Shown as "Likhet 78 %".
  final int percent;

  /// A small encoded image (PNG or JPEG) of the matched library figure.
  final Uint8List? figureThumb;

  @override
  bool operator ==(Object other) =>
      other is ScanGuess &&
      other.itemName == itemName &&
      other.percent == percent &&
      identical(other.figureThumb, figureThumb);

  @override
  int get hashCode => Object.hash(itemName, percent, figureThumb);
}

/// One item the scan looks for, and whether it has been seen.
@immutable
class ScanCoverageItem {
  const ScanCoverageItem({required this.itemName, required this.found});

  /// The equipment's name, already in the app's language.
  final String itemName;
  final bool found;

  @override
  bool operator ==(Object other) =>
      other is ScanCoverageItem &&
      other.itemName == itemName &&
      other.found == found;

  @override
  int get hashCode => Object.hash(itemName, found);
}

/// Everything the scan page shows. Immutable: the controller publishes a new
/// one for every change.
///
/// All texts in it ([coaching], [summary], [message], the item names) are
/// already in the app's language: the controller builds them with `tr`.
@immutable
class ScanViewState {
  const ScanViewState({
    this.phase = ScanPhase.needsPermission,
    this.progress = 0,
    this.downloadBytes,
    this.top3 = const [],
    this.coverage = const [],
    this.coaching,
    this.checking = false,
    this.torchOn = false,
    this.summary,
    this.message,
  });

  final ScanPhase phase;

  /// 0 to 100, for [ScanPhase.installing] and [ScanPhase.preparing].
  final int progress;

  /// Size of the model download, shown in [ScanPhase.needsModel].
  final int? downloadBytes;

  /// The best guesses, best first. The page shows at most three.
  final List<ScanGuess> top3;

  /// The items the scan looks for, in the order to show them.
  final List<ScanCoverageItem> coverage;

  /// A short hint for the user, such as "Håll still".
  final String? coaching;

  /// Whether a frame is being matched right now.
  final bool checking;

  /// Whether the torch is on.
  final bool torchOn;

  /// The text under the summary in [ScanPhase.stopped], such as
  /// "Bilderna sparas i Dokument".
  final String? summary;

  /// What went wrong: in [ScanPhase.error], [ScanPhase.permissionDenied],
  /// [ScanPhase.unsupported], or
  /// in [ScanPhase.needsModel] after a failed download.
  final String? message;

  ScanViewState copyWith({
    ScanPhase? phase,
    int? progress,
    int? downloadBytes,
    List<ScanGuess>? top3,
    List<ScanCoverageItem>? coverage,
    String? coaching,
    bool clearCoaching = false,
    bool? checking,
    bool? torchOn,
    String? summary,
    String? message,
    bool clearMessage = false,
  }) =>
      ScanViewState(
        phase: phase ?? this.phase,
        progress: progress ?? this.progress,
        downloadBytes: downloadBytes ?? this.downloadBytes,
        top3: top3 ?? this.top3,
        coverage: coverage ?? this.coverage,
        coaching: clearCoaching ? null : coaching ?? this.coaching,
        checking: checking ?? this.checking,
        torchOn: torchOn ?? this.torchOn,
        summary: summary ?? this.summary,
        message: clearMessage ? null : message ?? this.message,
      );
}

/// What the scan page talks to. The page only reads [state] and calls the
/// actions; it never opens the camera or the model itself.
abstract interface class ScanController {
  /// The current view state. The page rebuilds when it changes.
  ValueListenable<ScanViewState> get state;

  /// Asks for the camera and opens it, then goes on to
  /// [ScanPhase.needsModel], [ScanPhase.preparing] or [ScanPhase.ready].
  /// Also the retry after [ScanPhase.permissionDenied] and [ScanPhase.error].
  Future<void> requestPermission();

  /// Downloads the image model ([ScanPhase.installing]).
  Future<void> installModel();

  /// Starts filming and matching ([ScanPhase.scanning]). Also "Skanna igen"
  /// from [ScanPhase.stopped].
  Future<void> start();

  /// Stops and builds the summary ([ScanPhase.stopped]).
  Future<void> stop();

  /// Turns the torch on or off.
  Future<void> toggleTorch();

  /// Releases the camera and the model. The page calls it when it closes.
  void dispose();
}
