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

/// Optional extra: installing the model from a file the user copied to the
/// phone (the offline fallback). `GemmaService` implements it; fakes in
/// tests may too. Kept separate so existing `ModelInstaller` fakes still work.
abstract interface class ModelFileInstaller {
  /// Exact size in bytes of the right model file.
  int get expectedSizeBytes;

  /// Checks and installs [path] as the active model, under the catalog's
  /// file name. Throws [WrongModelFileException] for a wrong file.
  Future<void> installFromFile(String path);
}

/// The picked file is not the model file (wrong type or size).
class WrongModelFileException implements Exception {
  const WrongModelFileException();
  @override
  String toString() => 'WrongModelFileException';
}

/// Throws [WrongModelFileException] unless [name] and [sizeBytes] fit the
/// model file. The sha256 is not checked: hashing 2,6 GB on a phone takes
/// minutes, and the install itself checks the size.
void checkModelFile(
    {required String name,
    required int sizeBytes,
    required int expectedSizeBytes}) {
  if (!name.toLowerCase().endsWith('.litertlm') ||
      sizeBytes != expectedSizeBytes) {
    throw const WrongModelFileException();
  }
}
