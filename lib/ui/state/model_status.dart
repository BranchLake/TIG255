import 'package:flutter/foundation.dart';

import '../../ai/model_installer.dart';

/// Where the on-device model is.
enum ModelPhase {
  /// Asking the installer whether the model is on the device.
  checking,

  /// The device can't run the model (e.g. an x86_64 emulator).
  unsupported,

  /// Supported, but the model isn't downloaded.
  notInstalled,

  /// The download is running; see [ModelStatus.progress].
  downloading,

  /// The last download failed; see [ModelStatus.error].
  failed,

  /// The model is on the device.
  installed,
}

@immutable
class ModelStatus {
  const ModelStatus(this.phase, {this.progress = 0, this.error});

  final ModelPhase phase;

  /// Download progress in percent (0–100).
  final int progress;

  /// Technical error from the last failed download. Never shown as is.
  final Object? error;
}

/// The engine the AI-status chip shows (README §5). Online AI (Gemini)
/// doesn't exist yet, and mode switching comes in Issue #7.
enum AiMode { none, onDevice, online }

/// Shared model state: read by the setup flow, the AI-status chip and Mer.
///
/// The download lives here, not in a widget, so it keeps running and
/// updates the chip when the user leaves the download screen.
class ModelStatusController extends ValueNotifier<ModelStatus> {
  ModelStatusController(this.installer)
      : super(ModelStatus(installer.isSupportedHere
            ? ModelPhase.checking
            : ModelPhase.unsupported));

  final ModelInstaller installer;
  bool _disposed = false;

  double get downloadSizeGb => installer.downloadSizeGb;

  /// The chip's mode: on the phone only when the model is installed.
  AiMode get aiMode =>
      value.phase == ModelPhase.installed ? AiMode.onDevice : AiMode.none;

  /// Asks the installer whether the model is already on the device.
  Future<void> refresh() async {
    if (!installer.isSupportedHere) {
      _set(const ModelStatus(ModelPhase.unsupported));
      return;
    }
    if (value.phase == ModelPhase.downloading) return;
    try {
      final downloaded = await installer.isDownloaded();
      _set(ModelStatus(
          downloaded ? ModelPhase.installed : ModelPhase.notInstalled));
    } catch (_) {
      // Can't tell: treat it as not downloaded. The app works without AI.
      _set(const ModelStatus(ModelPhase.notInstalled));
    }
  }

  /// Downloads the model. Never throws: a failure ends in
  /// [ModelPhase.failed].
  Future<void> download() async {
    if (!installer.isSupportedHere) {
      _set(const ModelStatus(ModelPhase.unsupported));
      return;
    }
    if (value.phase == ModelPhase.downloading ||
        value.phase == ModelPhase.installed) {
      return;
    }
    _set(const ModelStatus(ModelPhase.downloading));
    try {
      await installer.install(onProgress: (percent) {
        if (value.phase != ModelPhase.downloading) return;
        _set(ModelStatus(ModelPhase.downloading,
            progress: percent.clamp(0, 100)));
      });
      _set(const ModelStatus(ModelPhase.installed, progress: 100));
    } catch (e) {
      _set(ModelStatus(ModelPhase.failed, error: e));
    }
  }

  void _set(ModelStatus status) {
    if (!_disposed) value = status;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
