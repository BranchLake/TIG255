import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:path_provider/path_provider.dart';

import 'library_exception.dart';
import 'library_repository.dart';

/// Where [LibraryInstaller.install] put the package.
class InstalledLibrary {
  const InstalledLibrary({
    required this.path,
    required this.version,
    required this.reused,
  });

  /// Absolute path of the installed `library.sqlite`.
  final String path;

  /// `library_version` from the bundled `manifest.json`.
  final String version;

  /// True if the file was already installed and unchanged, so nothing was
  /// copied.
  final bool reused;
}

/// Copies the bundled library from the app's assets to a file, so SQLite
/// can open it (assets inside the APK are not files).
///
/// Layout: `<base>/library/<version>/library.sqlite`, plus a stamp file
/// `library.sqlite.stamp` that holds the package's fingerprint (version,
/// size and a 64-bit FNV-1a hash of the bytes). The copy is reused while
/// the stamp matches the bundled package, so a new app build with a
/// changed package (a new `library_version`, or the same version with
/// other bytes) is installed again on its first launch.
///
/// Writes go to a temp file first and are renamed into place, so a crash
/// mid-copy never leaves a half-written package behind.
class LibraryInstaller {
  LibraryInstaller._();

  static const databaseAsset = 'assets/library/library.sqlite';
  static const manifestAsset = 'assets/library/manifest.json';

  /// Folder under the base directory that holds one folder per version.
  static const folderName = 'library';
  static const fileName = 'library.sqlite';
  static const _stampSuffix = '.stamp';
  static const _tempSuffix = '.tmp';

  static final _safeVersion = RegExp(r'^[0-9A-Za-z][0-9A-Za-z._-]{0,63}$');

  /// Installs the bundled package (if needed) in the app support
  /// directory, opens it read-only, and deletes other installed versions.
  ///
  /// Throws [LibraryException]. [bundle] and [baseDir] are for tests;
  /// they default to `rootBundle` and the app support directory.
  static Future<LibraryRepository> openBundled({
    AssetBundle? bundle,
    Directory? baseDir,
  }) async {
    final Directory base;
    try {
      base = baseDir ?? await getApplicationSupportDirectory();
    } catch (e) {
      throw LibraryException(LibraryErrorKind.installFailed, cause: e);
    }
    final installed = await install(bundle ?? rootBundle, base);
    final repo = LibraryRepository.openFile(installed.path);
    await deleteOtherVersions(base, keep: installed.version);
    return repo;
  }

  /// Copies the package from [bundle] to [baseDir], unless an identical
  /// copy is already there. Does not open it.
  static Future<InstalledLibrary> install(
    AssetBundle bundle,
    Directory baseDir,
  ) async {
    final version = await _bundledVersion(bundle);
    final Uint8List bytes;
    try {
      final data = await bundle.load(databaseAsset);
      bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } catch (e) {
      throw LibraryException(LibraryErrorKind.missing, cause: e);
    }
    final fingerprint = '$version ${bytes.length} ${_fnv1a64(bytes)}';

    final dir = Directory(_join(baseDir.path, folderName, version));
    final target = File(_join(dir.path, fileName));
    final stamp = File('${target.path}$_stampSuffix');
    try {
      if (await _isInstalled(target, stamp, fingerprint, bytes.length)) {
        return InstalledLibrary(
          path: target.path,
          version: version,
          reused: true,
        );
      }
      await dir.create(recursive: true);
      // The stamp goes first, so a crash below can't leave a stamp that
      // vouches for an old or partial file.
      if (await stamp.exists()) await stamp.delete();
      await _writeAtomically(target, bytes);
      await _writeAtomically(stamp, utf8.encode(fingerprint));
    } on FileSystemException catch (e) {
      throw LibraryException(LibraryErrorKind.installFailed, cause: e);
    }
    return InstalledLibrary(path: target.path, version: version, reused: false);
  }

  /// Deletes every installed version under [baseDir] except [keep].
  /// Errors are ignored: an old copy only wastes space.
  static Future<void> deleteOtherVersions(
    Directory baseDir, {
    required String keep,
  }) async {
    final root = Directory(_join(baseDir.path, folderName));
    try {
      if (!await root.exists()) return;
      await for (final entry in root.list(followLinks: false)) {
        final name = entry.path.split(Platform.pathSeparator).last;
        if (name == keep) continue;
        try {
          await entry.delete(recursive: true);
        } on FileSystemException {
          // Try again on the next launch.
        }
      }
    } on FileSystemException {
      // Nothing to clean up, or not readable.
    }
  }

  static Future<String> _bundledVersion(AssetBundle bundle) async {
    final Object? manifest;
    try {
      final data = await bundle.load(manifestAsset);
      manifest = jsonDecode(
        utf8.decode(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        ),
      );
    } on FormatException catch (e) {
      throw LibraryException(LibraryErrorKind.corrupt, cause: e);
    } catch (e) {
      throw LibraryException(LibraryErrorKind.missing, cause: e);
    }
    final version = manifest is Map ? manifest['library_version'] : null;
    // The version becomes a folder name: allow nothing that could escape.
    if (version is! String || !_safeVersion.hasMatch(version)) {
      throw LibraryException(
        LibraryErrorKind.corrupt,
        cause: 'Bad library_version in manifest.json: $version',
      );
    }
    return version;
  }

  static Future<bool> _isInstalled(
    File target,
    File stamp,
    String fingerprint,
    int length,
  ) async {
    if (!await target.exists() || !await stamp.exists()) return false;
    if (await target.length() != length) return false;
    return await stamp.readAsString() == fingerprint;
  }

  static Future<void> _writeAtomically(File target, List<int> bytes) async {
    final temp = File('${target.path}$_tempSuffix');
    // Truncates a temp file left behind by an earlier crash.
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(target.path);
  }

  static String _join(String a, String b, [String? c]) {
    final sep = Platform.pathSeparator;
    return c == null ? '$a$sep$b' : '$a$sep$b$sep$c';
  }

  /// 64-bit FNV-1a of [bytes] as 16 hex digits. Relies on 64-bit integer
  /// wrap-around, which native Dart (Android, host tests) has.
  static String _fnv1a64(Uint8List bytes) {
    var hash = 0xcbf29ce484222325;
    const prime = 0x100000001b3;
    for (final b in bytes) {
      hash = (hash ^ b) * prime;
    }
    final high = (hash >>> 32).toRadixString(16).padLeft(8, '0');
    final low = (hash & 0xffffffff).toRadixString(16).padLeft(8, '0');
    return '$high$low';
  }
}
