import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../../ai/model_installer.dart';
import '../../language.dart';
import '../../ai/switching_analyzer.dart' show AiMode;

export '../../ai/switching_analyzer.dart' show AiMode;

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

/// Why the last install failed, for a Swedish message to the user.
enum ModelProblem { noInternet, noSpace, interrupted, wrongFile, other }

/// Text for [problem], in the app's language. Never shows technical details.
String modelProblemText(ModelProblem? problem) => switch (problem) {
      ModelProblem.noInternet => tr(
          'Ingen internetanslutning. Anslut till wifi och försök igen, eller '
              'välj en modellfil på telefonen.',
          'No internet connection. Connect to wifi and try again, or choose '
              'a model file on the phone.'),
      ModelProblem.noSpace => tr(
          'Det finns för lite ledigt utrymme på telefonen. Frigör lagring '
              'och försök igen.',
          'There is too little free space on the phone. Free up storage '
              'and try again.'),
      ModelProblem.interrupted => tr(
          'Nedladdningen avbröts. Försök igen, eller hoppa över.',
          'The download was interrupted. Try again, or skip.'),
      ModelProblem.wrongFile => tr(
          'Det är inte rätt modellfil. Välj filen gemma-4-E2B-it.litertlm.',
          'That is not the right model file. Choose the file '
              'gemma-4-E2B-it.litertlm.'),
      _ => tr('Nedladdningen misslyckades. Försök igen, eller hoppa över.',
          'The download failed. Try again, or skip.'),
    };

/// Sorts a technical install error into a [ModelProblem].
ModelProblem classifyModelError(Object e) {
  if (e is WrongModelFileException) return ModelProblem.wrongFile;
  final t = '${e.runtimeType} $e'.toLowerCase();
  if (e is SocketException ||
      t.contains('host lookup') ||
      t.contains('unknownhost') ||
      t.contains('unreachable') ||
      t.contains('no internet') ||
      t.contains('network')) {
    return ModelProblem.noInternet;
  }
  if (t.contains('enospc') ||
      t.contains('no space') ||
      t.contains('space left') ||
      t.contains('storage')) {
    return ModelProblem.noSpace;
  }
  if (e is HttpException ||
      t.contains('timeout') ||
      t.contains('connection') ||
      t.contains('interrupt') ||
      t.contains('download')) {
    return ModelProblem.interrupted;
  }
  return ModelProblem.other;
}

/// Picks the model file; returns its path, or null when cancelled.
typedef ModelFilePicker = Future<String?> Function();

Future<String?> _pickWithFilePicker() async {
  final result = await FilePicker.pickFiles();
  return result.isEmpty ? null : result.first.path;
}

@immutable
class ModelStatus {
  const ModelStatus(this.phase, {this.progress = 0, this.error, this.problem});

  /// What went wrong when [phase] is [ModelPhase.failed].
  final ModelProblem? problem;

  final ModelPhase phase;

  /// Download progress in percent (0–100).
  final int progress;

  /// Technical error from the last failed download. Never shown as is.
  final Object? error;
}

/// Shared model state: read by the setup flow, the AI-status chip and Mer.
///
/// The download lives here, not in a widget, so it keeps running and
/// updates the chip when the user leaves the download screen.
class ModelStatusController extends ValueNotifier<ModelStatus> {
  ModelStatusController(this.installer, {ModelFilePicker? pickFile})
      : _pickFile = pickFile ?? _pickWithFilePicker,
        super(ModelStatus(installer.isSupportedHere
            ? ModelPhase.checking
            : ModelPhase.unsupported));

  final ModelInstaller installer;
  final ModelFilePicker _pickFile;

  /// True when the model can be installed from a file on the phone.
  bool get canInstallFromFile =>
      installer.isSupportedHere && installer is ModelFileInstaller;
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
      _set(ModelStatus(ModelPhase.failed,
          error: e, problem: classifyModelError(e)));
    }
  }

  /// Lets the user pick the model file and installs it. Never throws: a
  /// wrong file or a failure ends in [ModelPhase.failed]. A cancelled
  /// picker changes nothing.
  Future<void> installFromFile() async {
    final fileInstaller = installer;
    if (!canInstallFromFile || fileInstaller is! ModelFileInstaller) return;
    if (value.phase == ModelPhase.downloading ||
        value.phase == ModelPhase.installed) {
      return;
    }
    final String? path;
    try {
      path = await _pickFile();
    } catch (e) {
      _set(ModelStatus(ModelPhase.failed, error: e, problem: ModelProblem.other));
      return;
    }
    if (path == null) return;
    _set(const ModelStatus(ModelPhase.downloading));
    try {
      await (fileInstaller as ModelFileInstaller).installFromFile(path);
      _set(const ModelStatus(ModelPhase.installed, progress: 100));
    } catch (e) {
      _set(ModelStatus(ModelPhase.failed,
          error: e, problem: classifyModelError(e)));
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
