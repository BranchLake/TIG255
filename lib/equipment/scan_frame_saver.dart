import 'dart:convert';
import 'dart:typed_data';

import '../language.dart';
import '../storage/storage.dart';
import 'equipment_controller.dart';

/// The most scan photos kept per equipment item, over all scans.
const maxScanPhotosPerItem = 2;

/// One frame the live scan picked as among the best for an item.
class ScanFrameToSave {
  const ScanFrameToSave({
    required this.itemId,
    required this.itemLabel,
    this.stepIds = const [],
    required this.bytes,
    required this.score,
    required this.capturedAt,
  });

  /// Stable id of the equipment item, e.g. `ventilationsaggregat`.
  final String itemId;

  /// The item's Swedish name, e.g. `Ventilationsaggregat`.
  final String itemLabel;

  /// Guide steps for the item. The photo is linked to the first one.
  final List<String> stepIds;

  /// The encoded frame: JPEG, PNG or BMP.
  final Uint8List bytes;

  /// Higher is better. Compared with earlier scan photos of the same item.
  final double score;
  final DateTime capturedAt;
}

/// A frame that could not be saved.
class ScanSaveError {
  const ScanSaveError({required this.itemId, required this.message});

  final String itemId;

  /// A message for the user, in the app's language.
  final String message;

  @override
  String toString() => 'ScanSaveError($itemId, $message)';
}

/// What [ScanFrameSaver.saveScan] did. Every frame passed in counts once:
/// `saved + skipped + errors.length` is the number of frames.
class ScanSaveResult {
  const ScanSaveResult({
    this.saved = 0,
    this.skipped = 0,
    this.replaced = 0,
    this.errors = const [],
    this.savedPhotos = const [],
  });

  /// Frames stored as new photos.
  final int saved;

  /// Frames not stored because better photos of the item were kept.
  final int skipped;

  /// Older scan photos removed because new frames scored higher.
  final int replaced;
  final List<ScanSaveError> errors;

  /// The rows of the stored frames.
  final List<MediaRef> savedPhotos;

  @override
  String toString() => 'ScanSaveResult(saved: $saved, skipped: $skipped, '
      'replaced: $replaced, errors: $errors)';
}

/// The item and score of a scan photo. A scan photo is tagged with
/// `source = 'scan'` ([MediaRef.isScanPhoto]); its item id and score are
/// kept in its stored file name, which starts with
/// `scan.<item id, base64url>.<score × 10⁶>.`. The user can't change file
/// names or the tag, only labels and step links.
class ScanPhotoInfo {
  const ScanPhotoInfo({required this.itemId, required this.score});

  final String itemId;
  final double score;

  static const _tag = 'scan';

  /// The file name prefix for a frame of [itemId] with [score].
  static String fileNamePrefix(String itemId, double score) {
    final id = base64Url.encode(utf8.encode(itemId)).replaceAll('=', '');
    final micro = (score.clamp(-1e9, 1e9) * 1e6).round();
    return '$_tag.$id.$micro.';
  }

  /// The scan data of [photo], or null if it is not a tagged scan photo.
  static ScanPhotoInfo? of(MediaRef photo) {
    if (!photo.isScanPhoto) return null;
    final name = photo.filePath.split('/').last;
    final parts = name.split('.');
    if (parts.length != 5 || parts[0] != _tag) return null;
    final micro = int.tryParse(parts[2]);
    if (micro == null || parts[1].isEmpty) return null;
    try {
      final id = utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
      return ScanPhotoInfo(itemId: id, score: micro / 1e6);
    } catch (_) {
      return null;
    }
  }
}

/// Saves the best frames of a live scan as the user's own photos under
/// Dokument → "Mina dokument och bilder", through [controller]. No video
/// is stored.
///
/// Rules: at most [maxScanPhotosPerItem] photos per item, counting photos
/// from earlier scans; weaker older scan photos are replaced. Photos the
/// user added by hand are never removed.
///
/// The heavy part, decoding and re-encoding each frame, runs in the
/// engine's image codec off the UI thread; files are written
/// asynchronously, one frame at a time to keep memory low. Calls are
/// queued, so two scans never interleave.
class ScanFrameSaver {
  ScanFrameSaver(this.controller);

  final EquipmentController controller;

  Future<void> _queue = Future.value();

  /// Saves [frames]. Never throws: problems end up in
  /// [ScanSaveResult.errors].
  Future<ScanSaveResult> saveScan(List<ScanFrameToSave> frames) {
    final run = _queue.then((_) => _guarded(frames));
    _queue = run;
    return run;
  }

  Future<ScanSaveResult> _guarded(List<ScanFrameToSave> frames) async {
    try {
      return await _save(frames);
    } catch (_) {
      return ScanSaveResult(errors: [
        ScanSaveError(
          itemId: '',
          message: tr('Det gick inte att spara bilderna från skanningen.',
              'The pictures from the scan could not be saved.'),
        ),
      ]);
    }
  }

  Future<ScanSaveResult> _save(List<ScanFrameToSave> frames) async {
    final errors = <ScanSaveError>[];
    final byItem = <String, List<ScanFrameToSave>>{};
    for (final f in frames) {
      if (f.itemId.isEmpty || !f.score.isFinite) {
        errors.add(_error(f));
      } else {
        (byItem[f.itemId] ??= []).add(f);
      }
    }

    final existing = <String, List<(MediaRef, ScanPhotoInfo)>>{};
    for (final p in controller.photos) {
      final info = ScanPhotoInfo.of(p);
      if (info != null) (existing[info.itemId] ??= []).add((p, info));
    }

    var skipped = 0;
    final saved = <MediaRef>[];
    final toRemove = <MediaRef>[];
    for (final MapEntry(key: itemId, value: newFrames) in byItem.entries) {
      final candidates = [
        for (final (ref, info)
            in existing[itemId] ?? <(MediaRef, ScanPhotoInfo)>[])
          _Candidate(info.score, ref.createdAt, old: ref),
        for (final f in newFrames) _Candidate(f.score, f.capturedAt, frame: f),
      ]..sort((a, b) {
          final byScore = b.score.compareTo(a.score);
          return byScore != 0 ? byScore : b.at.compareTo(a.at);
        });

      // Best first. A new frame that fails to save doesn't take a place, so
      // an older photo is never removed for a frame that wasn't stored.
      var kept = 0;
      for (final c in candidates) {
        final frame = c.frame;
        if (kept >= maxScanPhotosPerItem) {
          if (c.old != null) toRemove.add(c.old!);
          if (frame != null) skipped++;
          continue;
        }
        if (frame == null) {
          kept++;
          continue;
        }
        try {
          saved.add(await controller.addPhotoBytes(
            frame.bytes,
            label: 'Skanning: ${_name(frame)}',
            source: MediaRef.scanSource,
            stepId: frame.stepIds
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .firstOrNull,
            fileNamePrefix: ScanPhotoInfo.fileNamePrefix(itemId, frame.score),
          ));
          kept++;
        } catch (_) {
          errors.add(_error(frame));
        }
      }
    }

    var replaced = 0;
    for (final ref in toRemove) {
      try {
        controller.deletePhoto(ref);
        replaced++;
      } catch (_) {}
    }

    return ScanSaveResult(
      saved: saved.length,
      skipped: skipped,
      replaced: replaced,
      errors: errors,
      savedPhotos: saved,
    );
  }

  static String _name(ScanFrameToSave f) {
    final label = f.itemLabel.trim();
    return label.isEmpty ? f.itemId : label;
  }

  static ScanSaveError _error(ScanFrameToSave f) => ScanSaveError(
        itemId: f.itemId,
        message: tr('Det gick inte att spara bilden av ${_name(f)}.',
            'The picture of ${_name(f)} could not be saved.'),
      );
}

class _Candidate {
  _Candidate(this.score, this.at, {this.old, this.frame});

  final double score;
  final DateTime at;
  final MediaRef? old;
  final ScanFrameToSave? frame;
}
