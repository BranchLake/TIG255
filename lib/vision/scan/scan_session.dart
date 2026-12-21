import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../language.dart';
import '../figure_index.dart';
import '../image_embedder.dart';
import '../match_level.dart';
import '../own_photo_index.dart';
import 'equipment_catalog.dart';
import 'frame_encoder.dart';
import 'frame_quality.dart';
import 'scan_frame.dart';

/// Turns a raw frame into an encoded one. [encodeFrameInIsolate] in the
/// app; tests pass a fake.
typedef FrameEncoder = Future<EncodedFrame> Function(ScanFrame frame);

/// Weight of the newest frame in an item's smoothed score (an exponential
/// moving average over the embedded frames). 0.5 follows a pan to a new
/// item within one or two frames and keeps one odd frame from taking over.
const scanSmoothing = 0.5;

/// Frames, each with the same item on top at "Viss likhet" or better, that
/// make the item found. One frame at "Stark likhet" is enough.
const scanAgreeingFrames = 2;

/// Saved frames per item, the best first.
const scanBestFramesPerItem = 2;

/// Embedding failures in a row after which the scan stops.
const scanMaxFailuresInARow = 3;

/// A cosine similarity as a whole percentage, 0–100: the cosine times 100,
/// rounded, with negatives as 0. It is a similarity ("Likhet 72 %"), not a
/// probability: a 75 % match is exactly where "Stark likhet" starts, and
/// 55 % where "Viss likhet" starts.
int similarityPercent(double cosine) => (cosine * 100).round().clamp(0, 100);

/// What one frame says about one item.
class ItemEvidence {
  const ItemEvidence({
    required this.score,
    this.figureId,
    this.figureLabel,
    this.ownPhotoId,
  });

  /// Raw cosine of the best figure or own photo of the item.
  final double score;

  /// The best library figure of the item (null when an own photo won).
  final String? figureId;

  /// As printed, e.g. `Figur 03.1a`.
  final String? figureLabel;

  /// The best own photo of the item, when it beat every figure.
  final String? ownPhotoId;

  int get percent => similarityPercent(score);
  MatchLevel get level => matchLevelOf(score);
}

/// One of the top 3 guesses for what the camera sees now.
class ScanGuess {
  const ScanGuess({
    required this.item,
    required this.score,
    required this.evidence,
    required this.frame,
  });

  final ScanItem item;

  /// The item's smoothed score over the recent frames (a cosine).
  final double score;

  /// The newest frame's best match for the item: the figure to show.
  final ItemEvidence evidence;

  /// The newest embedded frame.
  final EncodedFrame frame;

  /// "Likhet" in whole percent, see [similarityPercent].
  int get percent => similarityPercent(score);
  MatchLevel get level => matchLevelOf(score);
}

/// An item that the scan has found.
class ScanCoverage {
  const ScanCoverage({required this.item, required this.bestScore});

  final ScanItem item;

  /// The best single-frame score among the frames that had it on top.
  final double bestScore;

  int get bestPercent => similarityPercent(bestScore);
}

/// A frame kept for an item, to be saved to Dokument.
class ScanShot {
  const ScanShot({
    required this.frame,
    required this.evidence,
  });

  final EncodedFrame frame;
  final ItemEvidence evidence;

  double get score => evidence.score;
  int get percent => evidence.percent;
}

/// How many frames went where.
class ScanCounts {
  const ScanCounts({
    this.received = 0,
    this.droppedBusy = 0,
    this.tooDark = 0,
    this.blurry = 0,
    this.duplicate = 0,
    this.embedded = 0,
    this.failed = 0,
  });

  /// Every frame the source delivered while running.
  final int received;

  /// Dropped unseen while an embedding was in flight.
  final int droppedBusy;
  final int tooDark;
  final int blurry;
  final int duplicate;

  /// Embedded and scored.
  final int embedded;

  /// Embedding or ranking failed.
  final int failed;

  ScanCounts copyWith({
    int? received,
    int? droppedBusy,
    int? tooDark,
    int? blurry,
    int? duplicate,
    int? embedded,
    int? failed,
  }) =>
      ScanCounts(
        received: received ?? this.received,
        droppedBusy: droppedBusy ?? this.droppedBusy,
        tooDark: tooDark ?? this.tooDark,
        blurry: blurry ?? this.blurry,
        duplicate: duplicate ?? this.duplicate,
        embedded: embedded ?? this.embedded,
        failed: failed ?? this.failed,
      );
}

enum ScanStatus {
  /// Not started yet.
  idle,

  /// Taking frames.
  running,

  /// Stopped by [ScanSession.stop]; the results stay.
  stopped,

  /// Stopped after [scanMaxFailuresInARow] failures; see [ScanState.error].
  failed,
}

/// Everything the scan page shows. Immutable; a new one per change.
class ScanState {
  const ScanState({
    this.status = ScanStatus.idle,
    this.top3 = const [],
    this.coverage = const {},
    this.bestFrames = const {},
    this.lastRejection,
    this.counts = const ScanCounts(),
    this.error,
  });

  final ScanStatus status;

  /// The three items most like what the camera sees now, best first.
  final List<ScanGuess> top3;

  /// The found items by [ScanItem.id], in the order they were found.
  final Map<String, ScanCoverage> coverage;

  /// Up to [scanBestFramesPerItem] frames per item id, best first: frames
  /// that had the item on top at "Viss likhet" or better.
  final Map<String, List<ScanShot>> bestFrames;

  /// Why the latest frame looked at was not embedded, for coaching. Null
  /// once a frame is embedded.
  final FrameRejection? lastRejection;
  final ScanCounts counts;

  /// The latest embedding failure, in the app's language. Cleared by the
  /// next successful frame.
  final String? error;

  bool get isRunning => status == ScanStatus.running;

  ScanState copyWith({
    ScanStatus? status,
    List<ScanGuess>? top3,
    Map<String, ScanCoverage>? coverage,
    Map<String, List<ScanShot>>? bestFrames,
    FrameRejection? Function()? lastRejection,
    ScanCounts? counts,
    String? Function()? error,
  }) =>
      ScanState(
        status: status ?? this.status,
        top3: top3 ?? this.top3,
        coverage: coverage ?? this.coverage,
        bestFrames: bestFrames ?? this.bestFrames,
        lastRejection:
            lastRejection == null ? this.lastRejection : lastRejection(),
        counts: counts ?? this.counts,
        error: error == null ? this.error : error(),
      );
}

/// The guided scan's engine: takes frames from [source], drops the dark,
/// blurry and repeated ones, embeds one frame at a time and matches it
/// against the library figures and the user's own photos, by catalog item.
///
/// Call `figures.prepare()` first: an unprepared index embeds all its
/// figures on the first frame. Never throws to the caller; failures become
/// [ScanState.error] and [ScanStatus.failed].
class ScanSession {
  ScanSession({
    required this.source,
    required this.figures,
    this.ownPhotos,
    this.catalog = equipmentCatalog,
    FrameEncoder? encode,
  })  : _encode = encode ?? encodeFrameInIsolate,
        _bySection = itemsBySection(catalog);

  final FrameSource source;
  final FigureIndex figures;

  /// The user's own photos; they count for the item named by their label,
  /// or for the one item of their step.
  final OwnPhotoIndex? ownPhotos;
  final List<ScanItem> catalog;
  final FrameEncoder _encode;
  final Map<String, ScanItem> _bySection;

  final ValueNotifier<ScanState> _state = ValueNotifier(const ScanState());

  /// The scan's state. Listen to it to redraw.
  ValueListenable<ScanState> get state => _state;

  StreamSubscription<ScanFrame>? _subscription;
  bool _busy = false;
  bool _disposed = false;
  int? _lastHash;
  int _failuresInARow = 0;
  final Map<String, double> _smoothed = {};
  final Map<String, int> _agreeing = {};

  ImageEmbedder get _embedder => figures.embedder;

  /// Starts taking frames. Does nothing while running or after [dispose].
  void start() {
    if (_disposed || _subscription != null) return;
    _failuresInARow = 0;
    _set(_state.value.copyWith(
      status: ScanStatus.running,
      error: () => null,
    ));
    try {
      _subscription = source.frames().listen(
        _onFrame,
        onError: (Object e) => _fail(e),
        onDone: () {
          _subscription = null;
          if (_state.value.isRunning) {
            _set(_state.value.copyWith(status: ScanStatus.stopped));
          }
        },
      );
    } catch (e) {
      _fail(e);
      _stopWith(ScanStatus.failed);
    }
  }

  /// Stops taking frames. The results stay; [start] goes on from them. An
  /// embedding in flight still finishes and counts.
  Future<void> stop() async {
    await _stopWith(ScanStatus.stopped);
  }

  /// Stops and releases the session. Its state no longer changes.
  Future<void> dispose() async {
    if (_disposed) return;
    final sub = _subscription;
    _subscription = null;
    _disposed = true;
    try {
      await sub?.cancel();
    } catch (_) {}
    _state.dispose();
  }

  Future<void> _stopWith(ScanStatus status) async {
    final sub = _subscription;
    _subscription = null;
    if (!_disposed) _set(_state.value.copyWith(status: status));
    try {
      await sub?.cancel();
    } catch (_) {}
  }

  void _onFrame(ScanFrame frame) {
    if (_disposed || _subscription == null) return;
    var counts = _state.value.counts;
    counts = counts.copyWith(received: counts.received + 1);
    if (_busy) {
      _set(_state.value.copyWith(
          counts: counts.copyWith(droppedBusy: counts.droppedBusy + 1)));
      return;
    }
    final FrameQuality quality;
    try {
      quality = assessFrame(frame, lastEmbeddedHash: _lastHash);
    } catch (e) {
      _set(_state.value.copyWith(counts: counts));
      _fail(e);
      return;
    }
    if (quality.rejection case final reason?) {
      counts = switch (reason) {
        FrameRejection.tooDark => counts.copyWith(tooDark: counts.tooDark + 1),
        FrameRejection.blurry => counts.copyWith(blurry: counts.blurry + 1),
        FrameRejection.duplicate =>
          counts.copyWith(duplicate: counts.duplicate + 1),
      };
      _set(_state.value.copyWith(counts: counts, lastRejection: () => reason));
      return;
    }
    _set(_state.value.copyWith(counts: counts, lastRejection: () => null));
    _lastHash = quality.hash;
    _busy = true;
    unawaited(_embedAndScore(frame).whenComplete(() => _busy = false));
  }

  Future<void> _embedAndScore(ScanFrame frame) async {
    try {
      final encoded = await _encode(frame);
      final vector = await _embedder.embedCameraFrame(encoded.bytes);
      if (vector.isEmpty) throw StateError('Empty frame vector');
      final figureMatches = await figures.rankVector(vector, topK: null);
      var ownMatches = const <OwnPhotoMatch>[];
      try {
        ownMatches = await ownPhotos?.rankVector(vector, topK: null) ??
            const <OwnPhotoMatch>[];
      } catch (e) {
        debugPrint('Skanning: egna bilder hoppades över: $e');
      }
      if (_disposed) return;
      _failuresInARow = 0;
      _apply(encoded, _score(figureMatches, ownMatches));
    } catch (e) {
      if (_disposed) return;
      _fail(e);
    }
  }

  /// The frame's evidence per item: its best figure or own photo.
  Map<String, ItemEvidence> _score(
    List<FigureMatch> figureMatches,
    List<OwnPhotoMatch> ownMatches,
  ) {
    final best = <String, ItemEvidence>{};
    void offer(ScanItem item, ItemEvidence e) {
      final old = best[item.id];
      if (old == null || e.score > old.score) best[item.id] = e;
    }

    for (final m in figureMatches) {
      final item = _bySection[m.sectionId];
      if (item == null) continue; // an excluded section
      offer(
        item,
        ItemEvidence(score: m.score, figureId: m.figureId, figureLabel: m.label),
      );
    }
    for (final m in ownMatches) {
      final item = _itemOfOwnPhoto(m.photo);
      if (item == null) continue;
      offer(item, ItemEvidence(score: m.score, ownPhotoId: m.photo.id));
    }
    return best;
  }

  /// The item an own photo shows: the one its label names, or else the one
  /// item of its step. A step with several items (the door and its sealing
  /// strips) says nothing.
  ScanItem? _itemOfOwnPhoto(OwnPhoto photo) {
    final label = photo.label?.trim().toLowerCase();
    if (label != null && label.isNotEmpty) {
      for (final item in catalog) {
        if (label == item.svName.toLowerCase() ||
            label == item.enName.toLowerCase() ||
            label == item.id) {
          return item;
        }
      }
    }
    final step = photo.stepId;
    if (step == null) return null;
    final items = [
      for (final item in catalog)
        if (item.stepIds.contains(step)) item,
    ];
    return items.length == 1 ? items.single : null;
  }

  void _apply(EncodedFrame frame, Map<String, ItemEvidence> evidence) {
    final s = _state.value;
    // Smoothed scores; an item missing from this frame scores 0 in it.
    for (final item in catalog) {
      final now = evidence[item.id]?.score ?? 0;
      final before = _smoothed[item.id];
      _smoothed[item.id] =
          before == null ? now : scanSmoothing * now + (1 - scanSmoothing) * before;
    }
    final ranked = [
      for (final item in catalog)
        if (evidence[item.id] != null) item,
    ]..sort((a, b) => _smoothed[b.id]!.compareTo(_smoothed[a.id]!));
    final top3 = [
      for (final item in ranked.take(3))
        ScanGuess(
          item: item,
          score: _smoothed[item.id]!,
          evidence: evidence[item.id]!,
          frame: frame,
        ),
    ];

    // Found: only the frame's own top item counts, so one frame never
    // finds two look-alikes (the shelter door and the gas-tight door).
    var coverage = s.coverage;
    var bestFrames = s.bestFrames;
    final top = evidence.entries.isEmpty
        ? null
        : evidence.entries.reduce((a, b) => b.value.score > a.value.score ? b : a);
    if (top != null && top.value.level != MatchLevel.weak) {
      final item = catalog.firstWhere((i) => i.id == top.key);
      final e = top.value;
      final agreeing = _agreeing[item.id] = (_agreeing[item.id] ?? 0) + 1;
      final found = coverage[item.id];
      if (found != null) {
        if (e.score > found.bestScore) {
          coverage = {...coverage, item.id: ScanCoverage(item: item, bestScore: e.score)};
        }
      } else if (e.level == MatchLevel.strong || agreeing >= scanAgreeingFrames) {
        final strongest = [
          ...?s.bestFrames[item.id]?.map((f) => f.score),
          e.score,
        ].reduce((a, b) => a > b ? a : b);
        coverage = {
          ...coverage,
          item.id: ScanCoverage(item: item, bestScore: strongest),
        };
      }
      final shots = [
        ...?bestFrames[item.id],
        ScanShot(frame: frame, evidence: e),
      ]..sort((a, b) => b.score.compareTo(a.score));
      bestFrames = {
        ...bestFrames,
        item.id: shots.take(scanBestFramesPerItem).toList(),
      };
    }

    _set(s.copyWith(
      top3: top3,
      coverage: coverage,
      bestFrames: bestFrames,
      counts: s.counts.copyWith(embedded: s.counts.embedded + 1),
      error: () => null,
    ));
  }

  void _fail(Object error) {
    if (_disposed) return;
    debugPrint('Skanning: en bild kunde inte jämföras: $error');
    _failuresInARow++;
    final s = _state.value;
    _set(s.copyWith(
      counts: s.counts.copyWith(failed: s.counts.failed + 1),
      error: () => tr(
        'Bilden kunde inte jämföras med biblioteket.',
        'The picture could not be compared with the library.',
      ),
    ));
    if (_failuresInARow >= scanMaxFailuresInARow) {
      unawaited(_stopWith(ScanStatus.failed));
    }
  }

  void _set(ScanState value) {
    if (!_disposed) _state.value = value;
  }
}
