/// Downloads and installs the on-device AI model.
///
/// The UI talks to this interface instead of the `GemmaService` singleton,
/// so widget tests can inject a fake. `GemmaService` is the real one.
abstract interface class ModelInstaller {
  /// False on devices the engine has no native code for, such as
  /// x86_64 Android emulators.
  bool get isSupportedHere;

  /// Download size in gigabytes, for showing to the user.
  double get downloadSizeGb;

  /// True when the model file is already on the device.
  Future<bool> isDownloaded();

  /// Downloads the model if needed and makes it the active model.
  /// [onProgress] gets the download progress in percent (0–100).
  /// Throws if the download fails.
  Future<void> install({void Function(int percent)? onProgress});
}
