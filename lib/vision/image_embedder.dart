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

/// An [ImageEmbedder] that can embed a camera frame as it is: already
/// upright, small (`scanFrameMaxSide`) and holding pixels only, so the
/// decode and PNG re-encode of [ImageEmbedder.embedImage] can be skipped.
abstract interface class FrameEmbedder {
  /// The vector of an encoded frame (a BMP from `encodeFrame`), in the same
  /// space as [ImageEmbedder.embedImage]'s vectors.
  Future<List<double>> embedFrame(Uint8List encodedFrame);
}

extension EmbedCameraFrame on ImageEmbedder {
  /// [FrameEmbedder.embedFrame] when the embedder has it, otherwise
  /// [embedImage] (which re-encodes the frame first).
  Future<List<double>> embedCameraFrame(Uint8List encodedFrame) {
    final self = this;
    return self is FrameEmbedder
        ? (self as FrameEmbedder).embedFrame(encodedFrame)
        : embedImage(encodedFrame);
  }
}

/// EmbeddingGemma 2 Text + Vision 440M (768 dimensions) through
/// `flutter_edge_ai` / `flutter_edge_ai_litertlm`.
///
/// The model is installed next to Gemma, e.g. with
/// `FlutterEdgeAi.installEmbedder().fromCatalog(
/// LiteRtEmbedders.embeddinggemma2TextVision440m.generic).install()`.
/// Until it is, [isAvailable] is false.
class EdgeAiImageEmbedder implements ImageEmbedder, FrameEmbedder {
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

  /// A frame of at most [maxImageSide] is lossless BMP: [embedImage] would
  /// decode it, not resize it, and re-encode the same pixels as PNG, so the
  /// engine sees the same pixels and gives the same vector. Same model,
  /// task type and [modelId], so the vectors compare with the cached
  /// figure vectors. A larger input takes the [embedImage] path.
  @override
  Future<List<double>> embedFrame(Uint8List encodedFrame) async {
    if (!_isSmallBmp(encodedFrame)) return embedImage(encodedFrame);
    final model = await _open();
    return model.embed(
      edge.EmbeddingInput.image(encodedFrame),
      taskType: edge.TaskType.retrievalDocument,
    );
  }

  /// A BMP with both sides at most [maxImageSide].
  static bool _isSmallBmp(Uint8List b) {
    if (b.length < 26 || b[0] != 0x42 || b[1] != 0x4D) return false;
    final d = ByteData.sublistView(b);
    final w = d.getInt32(18, Endian.little);
    final h = d.getInt32(22, Endian.little).abs();
    return w > 0 && w <= maxImageSide && h > 0 && h <= maxImageSide;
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
