import '../language.dart';

/// Why the bundled library could not be used.
enum LibraryErrorKind {
  /// The package file is missing (not bundled, or deleted).
  missing,

  /// The file is not a readable library package (corrupt or truncated).
  corrupt,

  /// The package uses a schema version this app can't read.
  unsupportedSchema,

  /// Copying the package from the app's assets failed (e.g. disk full).
  installFailed,
}

/// The bundled library package could not be installed, opened or read.
///
/// [message] is a Swedish text the UI can show as is. [cause] keeps the
/// underlying error for logs.
class LibraryException implements Exception {
  const LibraryException(this.kind, {this.cause});

  final LibraryErrorKind kind;
  final Object? cause;

  /// A user-facing message, in the app's language.
  String get message => switch (kind) {
    LibraryErrorKind.missing ||
    LibraryErrorKind.corrupt ||
    LibraryErrorKind.unsupportedSchema => tr(
      'Biblioteket kunde inte öppnas.',
      'The library could not be opened.',
    ),
    LibraryErrorKind.installFailed => tr(
      'Biblioteket kunde inte installeras. Kontrollera att det finns '
          'ledigt lagringsutrymme och starta om appen.',
      'The library could not be installed. Check that there is free '
          'storage and restart the app.',
    ),
  };

  @override
  String toString() => 'LibraryException(${kind.name}): $cause';
}
