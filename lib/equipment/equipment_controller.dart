import 'dart:io';

import 'package:flutter/foundation.dart';

import '../language.dart';
import '../storage/storage.dart';
import 'equipment_pickers.dart';
import 'photo_sanitizer.dart';

/// A guide step an item can be linked to.
class StepOption {
  const StepOption(this.id, this.svTitle, {this.enTitle});
  final String id;
  final String svTitle;
  final String? enTitle;

  /// The title to show, in the app's language.
  String get title => isEnglish && enTitle != null ? enTitle! : svTitle;
}

/// The user's own photos and documents. Files live in [directory]
/// (app-private storage); rows live in the two stores. Photos are
/// re-encoded from pixels before they are saved, so no EXIF or GPS stays.
class EquipmentController extends ChangeNotifier {
  EquipmentController({
    required this._media,
    required this._documents,
    required this._pickers,
    required this.directory,
    this.steps = const [],
    Future<Uint8List> Function(Uint8List)? sanitize,
  }) : _sanitize = sanitize ?? stripPhotoMetadata {
    _reload();
  }

  final MediaStore _media;
  final UserDocumentStore _documents;
  final EquipmentPickers _pickers;
  final Directory directory;
  final List<StepOption> steps;
  final Future<Uint8List> Function(Uint8List) _sanitize;

  List<MediaRef> photos = const [];
  List<UserDocument> documents = const [];

  /// A Swedish message for the last failure, or null.
  String? error;

  var _counter = 0;

  void _reload() {
    photos = _media.list().where((m) => m.kind == MediaKind.photo).toList();
    documents = _documents.list();
    notifyListeners();
  }

  /// Photos not linked to a step.
  List<MediaRef> get unassignedPhotos =>
      _media.listUnassigned().where((m) => m.kind == MediaKind.photo).toList();

  String? stepTitle(String? stepId) {
    for (final s in steps) {
      if (s.id == stepId) return s.title;
    }
    return null;
  }

  File _newFile(String ext, {String prefix = ''}) {
    directory.createSync(recursive: true);
    return File('${directory.path}/$prefix'
        '${DateTime.now().microsecondsSinceEpoch}-${_counter++}$ext');
  }

  Future<void> addPhoto(PhotoSource source) async {
    error = null;
    try {
      final raw = await _pickers.pickPhoto(source);
      if (raw == null) return;
      final clean = await _sanitize(raw);
      final file = _newFile('.png')..writeAsBytesSync(clean);
      _media.add(filePath: file.path, kind: MediaKind.photo);
    } catch (_) {
      error = tr('Det gick inte att spara fotot.', 'The photo could not be saved.');
    }
    _reload();
  }

  /// Saves a photo that is already in memory (for example a frame from the
  /// scan) the same way as a picked photo: re-encoded from pixels, so no
  /// EXIF, GPS or XMP stays, copied to [directory] and given a media row.
  /// [source] tags the row (see [MediaRef.source]); [fileNamePrefix] goes
  /// first in the stored file's name.
  ///
  /// Unlike [addPhoto] it throws on failure and leaves [error] alone: the
  /// caller reports it.
  Future<MediaRef> addPhotoBytes(
    Uint8List bytes, {
    String? label,
    String? stepId,
    String? source,
    String fileNamePrefix = '',
  }) async {
    try {
      final clean = await _sanitize(bytes);
      final file = _newFile('.png', prefix: fileNamePrefix);
      await file.writeAsBytes(clean, flush: true);
      try {
        return _media.add(
            filePath: file.path,
            kind: MediaKind.photo,
            stepId: stepId,
            label: label,
            source: source);
      } catch (_) {
        _deleteFile(file.path);
        rethrow;
      }
    } finally {
      _reload();
    }
  }

  Future<void> addDocument() async {
    error = null;
    try {
      final picked = await _pickers.pickDocument();
      if (picked == null) return;
      final dot = picked.name.lastIndexOf('.');
      final ext = dot > 0 ? picked.name.substring(dot) : '';
      final copy = File(picked.path).copySync(_newFile(ext).path);
      _documents.add(filePath: copy.path, title: picked.name);
    } catch (_) {
      error = tr('Det gick inte att lägga till dokumentet.',
          'The document could not be added.');
    }
    _reload();
  }

  void renamePhoto(MediaRef ref, String label) =>
      _replacePhoto(ref, label: label.trim(), stepId: ref.stepId);

  void linkPhoto(MediaRef ref, String? stepId) =>
      _replacePhoto(ref, label: ref.label, stepId: stepId);

  void _replacePhoto(MediaRef ref,
      {required String? label, required String? stepId}) {
    _media.update(ref.id,
        stepId: stepId, label: (label == null || label.isEmpty) ? null : label);
    _reload();
  }

  void renameDocument(UserDocument doc, String title) {
    final t = title.trim();
    if (t.isEmpty) return;
    _documents.update(doc.id, title: t);
    _reload();
  }

  void deletePhoto(MediaRef ref) {
    _media.delete(ref.id);
    _deleteFile(ref.filePath);
    _reload();
  }

  void deleteDocument(UserDocument doc) {
    _documents.delete(doc.id);
    _deleteFile(doc.filePath);
    _reload();
  }

  void _deleteFile(String path) {
    try {
      File(path).deleteSync();
    } catch (_) {}
  }
}
