import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';

Future<void>? _initialized;

/// Initializes flutter_edge_ai once, for both on-device roles: Gemma (the
/// LiteRT-LM inference engine) and Kamerakoll's EmbeddingGemma (the LiteRT
/// embedding backend). The package registers no engine or backend of its
/// own, so without [LiteRtEmbeddingBackend] here every embedder load fails
/// with "No embedding backend registered", even after a finished download.
/// Every caller awaits the same call; a failed call is retried next time.
Future<void> ensureEdgeAiInitialized() =>
    _initialized ??= FlutterEdgeAi.initialize(
      inferenceEngines: [LiteRtLmEngine()],
      embeddingBackends: const [LiteRtEmbeddingBackend()],
    ).catchError((Object e, StackTrace s) {
      _initialized = null;
      Error.throwWithStackTrace(e, s);
    });
