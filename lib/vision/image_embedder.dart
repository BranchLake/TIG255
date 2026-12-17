import 'dart:typed_data';

import 'package:flutter_edge_ai/flutter_edge_ai.dart' as edge;
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart'
    show LiteRtEmbedders;

import '../ai/edge_ai_setup.dart';
import '../diagnostics/diag_log.dart';
import '../equipment/photo_sanitizer.dart';

/// Turns pictures (and short texts) into vectors that can be compared with
/// cosine similarity. Everything in `lib/vision` and the Kamerakoll page
/// sits behind this interface, so tests use a fake and the on-device model
/// (which needs an ARM64 phone) is one implementation.
abstract interface class ImageEmbedder {
  /// Names the model and its settings. It is stamped on the cached vectors,
  /// so a changed model rebuilds them.
  String get modelId;

  /// Whether the model is installed and can run on this device.
  Future<bool> isAvailable();

  /// The vector of an encoded image (PNG or JPEG).
  Future<List<double>> embedImage(Uint8List encodedImage);

  /// The vector of a text, in the same space as the image vectors.
  Future<List<double>> embedText(String text);
}

/// EmbeddingGemma 2 Text + Vision 440M (768 dimensions) through
/// `flutter_edge_ai` / `flutter_edge_ai_litertlm`.
///
/// The model is installed next to Gemma, e.g. with
/// `FlutterEdgeAi.installEmbedder().fromCatalog(
/// LiteRtEmbedders.embeddinggemma2TextVision440m.generic).install()`.
/// Until it is, [isAvailable] is false.
class EdgeAiImageEmbedder implements ImageEmbedder {
  EdgeAiImageEmbedder();

  /// The model id of the catalog entry, plus the longest image side we send.
  @override
  String get modelId =>
      '${LiteRtEmbedders.embeddinggemma2TextVision440m.id}@$maxImageSide';

  /// The engine ignores EXIF orientation and wants small images.
  static const maxImageSide = 1024;

  edge.EmbeddingModel? _model;
  String? _lastLoadError;

  Future<edge.EmbeddingModel> _open() async {
    final open = _model;
    if (open != null) return open;
    await ensureEdgeAiInitialized();
    return _model ??=
        await edge.FlutterEdgeAi.getActiveEmbedder(supportImage: true);
  }

  @override
  Future<bool> isAvailable() async {
    try {
      await _open();
      return true;
    } catch (e) {
      _model = null;
      // Once per distinct reason: this runs each time Kamerakoll opens.
      final reason = '${e.runtimeType}: $e';
      if (reason != _lastLoadError) {
        _lastLoadError = reason;
        DiagLog.instance.info('Kamerakoll', 'embedder not loaded | $reason');
      }
      return false;
    }
  }

  @override
  Future<List<double>> embedImage(Uint8List encodedImage) async {
    // Re-encoded from pixels: upright, no EXIF, at most [maxImageSide].
    final upright =
        await stripPhotoMetadata(encodedImage, maxSide: maxImageSide);
    final model = await _open();
    return model.embed(
      edge.EmbeddingInput.image(upright),
      taskType: edge.TaskType.retrievalDocument,
    );
  }

  @override
  Future<List<double>> embedText(String text) async {
    final model = await _open();
    return model.embed(
      edge.EmbeddingInput.text(text),
      taskType: edge.TaskType.retrievalQuery,
    );
  }

  Future<void> close() async {
    final model = _model;
    _model = null;
    await model?.close();
  }
}
