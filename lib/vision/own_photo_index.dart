import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../equipment/equipment_controller.dart';
import 'figure_index.dart';
import 'image_embedder.dart';
import 'match_level.dart';

/// One of the user's own photos, as far as the index cares.
class OwnPhoto {
  const OwnPhoto({
    required this.id,
    required this.stamp,
    this.label,
    this.stepId,
    this.stepTitle,
  });

  /// Stable id of the photo.
  final String id;

  /// Changes when the picture changes (file modified time).
  final String stamp;
  final String? label;
  final String? stepId;
  final String? stepTitle;
}

/// Where the index gets the user's photos from. Tests use a fake.
abstract interface class OwnPhotoSource {
  List<OwnPhoto> photos();
  Future<Uint8List> bytes(OwnPhoto photo);
}

/// The photos under "Mina dokument och bilder". [controller] is read on
/// every call, because the controller may arrive after the index is made.
///
/// Photos the live scan saved ([MediaRef.isScanPhoto]) are left out, so
/// they never reach Kamerakoll, Fråga's image search or the scan itself.
class EquipmentOwnPhotoSource implements OwnPhotoSource {
  EquipmentOwnPhotoSource(this.controller);

  final EquipmentController? Function() controller;

  @override
  List<OwnPhoto> photos() {
    final c = controller();
    if (c == null) return const [];
    return [
      for (final m in c.photos)
        if (!m.isScanPhoto)
          OwnPhoto(
            id: '${m.id}',
            stamp: _mtime(m.filePath),
            label: m.label,
            stepId: m.stepId,
            stepTitle: c.stepTitle(m.stepId),
          ),
    ];
  }

  String _mtime(String path) {
    try {
      return '${File(path).lastModifiedSync().millisecondsSinceEpoch}';
    } catch (_) {
      return '0';
    }
  }

  @override
  Future<Uint8List> bytes(OwnPhoto photo) async {
    final c = controller();
    final ref = c?.photos.where((m) => '${m.id}' == photo.id).firstOrNull;
    if (ref == null) throw StateError('Fotot finns inte längre.');
    return File(ref.filePath).readAsBytes();
  }
}

/// A result of [OwnPhotoIndex.findSimilar].
class OwnPhotoMatch {
  const OwnPhotoMatch({required this.photo, required this.score});

  final OwnPhoto photo;
  final double score;

  MatchLevel get level => matchLevelOf(score);
}

/// The user's own photos as vectors. Cached in [cacheFile], stamped with the
/// model id; each entry carries the photo's stamp, so a changed photo is
/// embedded again and a removed photo drops out of the cache.
class OwnPhotoIndex {
  OwnPhotoIndex({
    required this.source,
    required this.embedder,
    required this.cacheFile,
  });

  final OwnPhotoSource source;
  final ImageEmbedder embedder;
  final File cacheFile;

  /// Number of photos embedded so far (for tests).
  @visibleForTesting
  int embeddedCount = 0;

  /// The [topK] own photos most like [photoBytes], best first. A photo that
  /// can't be read or embedded is skipped.
  Future<List<OwnPhotoMatch>> findSimilar(
    Uint8List photoBytes, {
    int topK = 3,
  }) async {
    final query = await embedder.embedImage(photoBytes);
    final vectors = await _vectors();
    final scored = [
      for (final p in source.photos())
        if (vectors[p.id] case final v?)
          OwnPhotoMatch(photo: p, score: cosineSimilarity(query, v)),
    ]..sort((a, b) => b.score.compareTo(a.score));
    return scored.take(topK).toList();
  }

  /// As [findSimilar], for an image vector the caller has already made
  /// with [embedder] (so one embedding can rank several indexes). [topK]
  /// null gives every photo.
  Future<List<OwnPhotoMatch>> rankVector(
    List<double> imageVector, {
    int? topK = 3,
  }) async {
    final vectors = await _vectors();
    final scored = [
      for (final p in source.photos())
        if (vectors[p.id] case final v?)
          OwnPhotoMatch(photo: p, score: cosineSimilarity(imageVector, v)),
    ]..sort((a, b) => b.score.compareTo(a.score));
    return topK == null ? scored : scored.take(topK).toList();
  }

  Future<Map<String, List<double>>> _vectors() async {
    final cached = _read();
    final photos = source.photos();
    final fresh = <String, List<double>>{};
    var changed = cached.length != photos.length;
    for (final p in photos) {
      final hit = cached[p.id];
      if (hit != null && hit.stamp == p.stamp) {
        fresh[p.id] = hit.vector;
        continue;
      }
      changed = true;
      try {
        fresh[p.id] = await embedder.embedImage(await source.bytes(p));
        embeddedCount++;
      } catch (e) {
        debugPrint('Kamerakoll: kunde inte läsa en egen bild: $e');
      }
    }
    if (changed) _write(fresh, photos);
    return fresh;
  }

  Map<String, ({String stamp, List<double> vector})> _read() {
    try {
      if (!cacheFile.existsSync()) return {};
      final json = jsonDecode(cacheFile.readAsStringSync());
      if (json is! Map || json['modelId'] != embedder.modelId) return {};
      return {
        for (final e in (json['photos'] as Map).entries)
          e.key as String: (
            stamp: (e.value as Map)['stamp'] as String,
            vector: [
              for (final v in (e.value as Map)['vector'] as List)
                (v as num).toDouble(),
            ],
          ),
      };
    } catch (_) {
      return {};
    }
  }

  void _write(Map<String, List<double>> vectors, List<OwnPhoto> photos) {
    try {
      cacheFile.parent.createSync(recursive: true);
      cacheFile.writeAsStringSync(jsonEncode({
        'modelId': embedder.modelId,
        'photos': {
          for (final p in photos)
            if (vectors[p.id] case final v?) p.id: {'stamp': p.stamp, 'vector': v},
        },
      }));
    } catch (e) {
      debugPrint('Kamerakoll: kunde inte spara bildvektorerna: $e');
    }
  }
}
