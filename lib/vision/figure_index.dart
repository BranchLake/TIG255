import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../library/library.dart';
import 'image_embedder.dart';
import 'match_level.dart';

/// A library figure that can be compared with a photo.
class FigureRecord {
  const FigureRecord({
    required this.id,
    required this.label,
    required this.sectionId,
    required this.assetPath,
    this.caption,
  });

  final String id;

  /// As printed, e.g. `Figur 7:43a`.
  final String label;
  final String sectionId;
  final String assetPath;
  final String? caption;
}

/// Where the index gets the figures from. Tests use a fake.
abstract interface class FigureSource {
  String get libraryVersion;
  Future<List<FigureRecord>> figures();
  Future<Uint8List> imageBytes(FigureRecord figure);
}

/// The bundled library: every figure with an image, from
/// [LibraryRepository.allFigures]. Images come from the asset bundle.
class LibraryFigureSource implements FigureSource {
  LibraryFigureSource(this.repository, {AssetBundle? bundle})
      : _bundle = bundle ?? rootBundle;

  final LibraryRepository repository;
  final AssetBundle _bundle;

  @override
  String get libraryVersion => repository.libraryVersion;

  @override
  Future<List<FigureRecord>> figures() async {
    final found = <String, FigureRecord>{};
    for (final f in repository.allFigures()) {
      final path = f.assetPath;
      if (path == null || f.kind != FigureKind.figure) continue;
      found[f.id] = FigureRecord(
        id: f.id,
        label: f.label,
        sectionId: f.sectionId,
        assetPath: path,
        caption: f.caption,
      );
    }
    return found.values.toList();
  }

  @override
  Future<Uint8List> imageBytes(FigureRecord figure) async =>
      (await _bundle.load(figure.assetPath)).buffer.asUint8List();
}

/// One result of [FigureIndex.findSimilar].
class FigureMatch {
  const FigureMatch({
    required this.figureId,
    required this.label,
    required this.sectionId,
    required this.assetPath,
    required this.score,
    this.caption,
  });

  final String figureId;
  final String label;
  final String sectionId;
  final String assetPath;
  final String? caption;

  /// Cosine similarity, -1 to 1.
  final double score;

  MatchLevel get level => matchLevelOf(score);
}

/// Cosine similarity of two vectors. 0 for an empty or all-zero vector.
double cosineSimilarity(List<double> a, List<double> b) {
  if (a.length != b.length) {
    throw ArgumentError('Vectors differ in length: ${a.length} / ${b.length}');
  }
  var dot = 0.0, na = 0.0, nb = 0.0;
  for (var i = 0; i < a.length; i++) {
    dot += a[i] * b[i];
    na += a[i] * a[i];
    nb += b[i] * b[i];
  }
  if (na == 0 || nb == 0) return 0;
  return dot / (sqrt(na) * sqrt(nb));
}

/// The library figures as vectors, built on first use and cached in
/// [cacheFile], stamped with the library version and the model id. A change
/// of either rebuilds the cache.
class FigureIndex {
  FigureIndex({
    required this.source,
    required this.embedder,
    required this.cacheFile,
    this.sectionsOfStep,
  });

  final FigureSource source;
  final ImageEmbedder embedder;
  final File cacheFile;

  /// The library sections a step cites. Figures of those sections rank
  /// higher when `findSimilar` is given a `stepId`.
  final Set<String> Function(String stepId)? sectionsOfStep;

  /// Added to the score of a figure from the step's own sections when
  /// ranking. The reported score stays the raw cosine.
  static const stepBoost = 0.05;

  /// The cache is written after this many new vectors, so a build that is
  /// stopped (the app closed, the phone restarted) goes on where it was.
  static const saveEvery = 16;

  Future<Map<String, List<double>>>? _building;
  List<FigureRecord> _records = const [];
  bool _ready = false;

  /// While the vectors are being built: how many of how many figures are
  /// done. Null otherwise.
  final ValueNotifier<({int done, int total})?> progress = ValueNotifier(null);

  /// Number of times figures were embedded (for tests).
  @visibleForTesting
  int embeddedCount = 0;

  Future<bool> isAvailable() => embedder.isAvailable();

  /// Whether every figure has a vector for this library and model. Reads
  /// only the cache, never the model.
  Future<bool> isPrepared() async {
    if (_ready) return true;
    final records = await source.figures();
    final cached = _readCache();
    if (cached == null || !records.every((r) => cached.containsKey(r.id))) {
      return false;
    }
    _records = records;
    _building ??= Future.value(cached);
    return _ready = true;
  }

  /// Builds the vectors of every figure that has none yet, and caches them.
  /// Concurrent calls share one build; [progress] follows it.
  Future<void> prepare() => _vectors();

  Future<Map<String, List<double>>> _vectors() =>
      _building ??= _load().catchError((Object e) {
        _building = null; // try again next time
        throw e;
      });

  Future<Map<String, List<double>>> _load() async {
    _records = await source.figures();
    final ids = {for (final r in _records) r.id};
    final vectors = {...?_readCache()}..removeWhere((id, _) => !ids.contains(id));
    final missing = [
      for (final r in _records)
        if (!vectors.containsKey(r.id)) r,
    ];
    if (missing.isNotEmpty) {
      final total = _records.length;
      var done = total - missing.length;
      progress.value = (done: done, total: total);
      try {
        for (var k = 0; k < missing.length; k++) {
          final r = missing[k];
          final v = await embedder.embedImage(await source.imageBytes(r));
          if (v.isEmpty) {
            // Not a vector: fail (Kamerakoll offers a retry) rather than let
            // it decide which cached vectors are stale.
            throw StateError('Empty vector for ${r.id}');
          }
          if (k == 0) {
            // Cached vectors of another length (another model build under
            // the same id) cannot be compared with this one: embed them anew.
            final stale = [
              for (final s in _records)
                if (vectors[s.id] case final c? when c.length != v.length) s,
            ];
            for (final s in stale) {
              vectors.remove(s.id);
            }
            missing.addAll(stale);
            done -= stale.length;
          }
          vectors[r.id] = v;
          embeddedCount++;
          progress.value = (done: ++done, total: total);
          if (done % saveEvery == 0) _writeCache(vectors);
        }
      } catch (_) {
        _writeCache(vectors); // keep what is done
        rethrow;
      } finally {
        progress.value = null;
      }
      _writeCache(vectors);
    }
    _ready = true;
    return vectors;
  }

  Map<String, List<double>>? _readCache() {
    try {
      if (!cacheFile.existsSync()) return null;
      final json = jsonDecode(cacheFile.readAsStringSync());
      if (json is! Map ||
          json['libraryVersion'] != source.libraryVersion ||
          json['modelId'] != embedder.modelId) {
        return null;
      }
      final raw = json['vectors'] as Map;
      final vectors = {
        for (final e in raw.entries)
          e.key as String: [for (final v in e.value as List) (v as num).toDouble()],
      };
      // Keep only vectors of the most common length: one of another length
      // would make every search throw. Dropped ones are embedded anew.
      final counts = <int, int>{};
      for (final v in vectors.values) {
        if (v.isNotEmpty) counts[v.length] = (counts[v.length] ?? 0) + 1;
      }
      if (counts.isEmpty) return {};
      final length =
          counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
      return vectors..removeWhere((_, v) => v.length != length);
    } catch (_) {
      return null;
    }
  }

  void _writeCache(Map<String, List<double>> vectors) {
    try {
      cacheFile.parent.createSync(recursive: true);
      cacheFile.writeAsStringSync(jsonEncode({
        'libraryVersion': source.libraryVersion,
        'modelId': embedder.modelId,
        'vectors': vectors,
      }));
    } catch (e) {
      debugPrint('Could not write the figure vectors: $e');
    }
  }

  /// The [topK] figures most like [photoBytes], best first.
  Future<List<FigureMatch>> findSimilar(
    Uint8List photoBytes, {
    String? stepId,
    int topK = 3,
  }) async =>
      _rank(await embedder.embedImage(photoBytes), stepId, topK,
          rebuildOnMismatch: true);

  /// As [findSimilar], for an image vector the caller has already made
  /// with [embedder] (so one embedding can rank several indexes). [topK]
  /// null gives every figure.
  Future<List<FigureMatch>> rankVector(
    List<double> imageVector, {
    String? stepId,
    int? topK = 3,
  }) =>
      _rank(imageVector, stepId, topK ?? 0,
          rebuildOnMismatch: true, all: topK == null);

  /// As [findSimilar], for a short text description instead of a photo.
  Future<List<FigureMatch>> findSimilarToText(
    String text, {
    String? stepId,
    int topK = 3,
  }) async =>
      _rank(await embedder.embedText(text), stepId, topK);

  /// Only an image [query] ([rebuildOnMismatch]) tells the length the
  /// figure vectors must have. A text query of another length scores no
  /// figure and leaves the cache alone.
  Future<List<FigureMatch>> _rank(
    List<double> query,
    String? stepId,
    int topK, {
    bool rebuildOnMismatch = false,
    bool all = false,
  }) async {
    if (query.isEmpty) throw StateError('Empty query vector');
    final started = _vectors();
    var vectors = await started;
    if (rebuildOnMismatch &&
        vectors.values.any((v) => v.length != query.length)) {
      // The model gives vectors of another length than the cache holds:
      // drop those and embed them anew. Searches at the same time share
      // one rebuild: only the first one starts it.
      if (identical(_building, started)) {
        _writeCache(
            {...vectors}..removeWhere((_, v) => v.length != query.length));
        _building = null;
        _ready = false;
      }
      vectors = await _vectors();
    }
    final stepSections = stepId == null
        ? const <String>{}
        : (sectionsOfStep?.call(stepId) ?? const <String>{});
    final scored = [
      for (final r in _records)
        if (vectors[r.id] case final v? when v.length == query.length)
          (r, cosineSimilarity(query, v)),
    ];
    double rank((FigureRecord, double) e) =>
        e.$2 + (stepSections.contains(e.$1.sectionId) ? stepBoost : 0);
    scored.sort((a, b) => rank(b).compareTo(rank(a)));
    return [
      for (final (r, s) in all ? scored : scored.take(topK))
        FigureMatch(
          figureId: r.id,
          label: r.label,
          sectionId: r.sectionId,
          assetPath: r.assetPath,
          caption: r.caption,
          score: s,
        ),
    ];
  }
}
