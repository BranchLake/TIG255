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

  /// A user-facing message in Swedish.
  String get message => switch (kind) {
    LibraryErrorKind.missing ||
    LibraryErrorKind.corrupt ||
    LibraryErrorKind.unsupportedSchema => 'Biblioteket kunde inte öppnas.',
    LibraryErrorKind.installFailed =>
      'Biblioteket kunde inte installeras. Kontrollera att det finns '
          'ledigt lagringsutrymme och starta om appen.',
  };

  @override
  String toString() => 'LibraryException(${kind.name}): $cause';
}
