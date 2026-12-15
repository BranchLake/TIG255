import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';

import 'model_installer.dart';

/// Runs Gemma 4 E2B (instruction-tuned) on the device with LiteRT-LM.
///
/// The model file (~2.6 GB) is downloaded from Hugging Face the first time
/// and then stays on the phone, so chatting works offline.
class GemmaService implements ModelInstaller {
  GemmaService._();

  static final GemmaService instance = GemmaService._();

  static final _variant = LiteRtLmModels.gemma4E2bIt.generic;

  static const _systemInstruction =
      'Du är en hjälpsam assistent i appen Shelter. '
      'Svara alltid på svenska. Svara tydligt och kort, '
      'om användaren inte ber om mer detaljer.';

  Future<void>? _initialized;
  InferenceModel? _model;

  /// False on devices the engine has no native code for, such as
  /// x86_64 Android emulators (only arm64 phones are supported).
  @override
  bool get isSupportedHere => _variant.backendsHere.isNotEmpty;

  /// Download size in gigabytes, for showing to the user.
  @override
  double get downloadSizeGb => _variant.file.sizeBytes / 1e9;

  Future<void> _ensureInitialized() => _initialized ??=
      FlutterEdgeAi.initialize(inferenceEngines: [LiteRtLmEngine()]);

  @override
  Future<bool> isDownloaded() async {
    await _ensureInitialized();
    return FlutterEdgeAi.isModelInstalled(_variant.file.installFilename);
  }

  /// Downloads the model if needed and makes it the active model.
  /// When the file is already on the device this returns quickly.
  ///
  /// On Android the download runs as a foreground service with a progress
  /// notification, so it keeps going when the screen turns off or the user
  /// leaves the app (see the service entries in AndroidManifest.xml).
  @override
  Future<void> install({void Function(int percent)? onProgress}) async {
    await _ensureInitialized();
    await FlutterEdgeAi.installModelFromCatalog(
      _variant,
      foreground: true,
    ).withProgress(onProgress ?? (_) {}).install();
  }

  /// The loaded model, loaded once. Switching [supportImage] reloads it,
  /// because the vision encoder is chosen when the model is created.
  Future<InferenceModel> loadModel({bool supportImage = false}) async {
    await install();
    if (_model != null && _modelHasImage != supportImage) {
      await _model!.close();
      _model = null;
    }
    _modelHasImage = supportImage;
    return _model ??= await FlutterEdgeAi.getActiveModel(
      maxTokens: 4096,
      supportImage: supportImage,
    );
  }

  bool _modelHasImage = false;

  /// Loads the model (once) and starts a new conversation.
  /// The caller must close the returned chat when it is done with it.
  Future<InferenceChat> openChat() async {
    await install();
    _model ??= await FlutterEdgeAi.getActiveModel(maxTokens: 4096);
    return _model!.openChat(
      systemInstruction: _systemInstruction,
      maxOutputTokens: 1024,
    );
  }
}
