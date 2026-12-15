/// Typed errors for reading a scanned handover code (Issue #11).
library;

/// Why a scanned handover code was rejected.
enum HandoverErrorKind {
  /// The text does not start with the app's prefix, so it is some other QR
  /// code (a web link, a ticket, ...).
  wrongPrefix,

  /// The prefix is ours but the format version is not one this app reads.
  unsupportedVersion,

  /// Bad base64, bad compressed data, bad JSON, or missing or wrongly typed
  /// fields.
  corrupt,

  /// Longer than any QR code can hold, too many steps, or it inflates to
  /// more than the size limit.
  tooLarge,

  /// The same step id appears more than once.
  duplicateStep,

  /// A doneAt lies more than one day after the receiving phone's clock.
  futureTimestamp,
}

/// Thrown when a scanned handover code cannot be used.
///
/// [message] is Swedish and may be shown to the user as is. [detail] is an
/// English note for logs and tests; never show it.
class HandoverException implements Exception {
  const HandoverException(this.kind, [this.detail]);

  final HandoverErrorKind kind;

  /// English diagnostic detail, or null. Not for the UI.
  final String? detail;

  /// The Swedish text to show the user.
  String get message => messageFor(kind);

  /// The Swedish text for [kind].
  static String messageFor(HandoverErrorKind kind) => switch (kind) {
    HandoverErrorKind.wrongPrefix => 'Koden kommer inte från Skyddsrum 48h.',
    HandoverErrorKind.unsupportedVersion =>
      'Koden kommer från en annan version av Skyddsrum 48h. Uppdatera appen '
          'på båda telefonerna och försök igen.',
    HandoverErrorKind.corrupt => 'Koden är skadad eller ofullständig.',
    HandoverErrorKind.tooLarge =>
      'Koden är för stor för att komma från Skyddsrum 48h.',
    HandoverErrorKind.duplicateStep =>
      'Koden innehåller samma steg mer än en gång.',
    HandoverErrorKind.futureTimestamp =>
      'Koden innehåller tider som ligger i framtiden. Kontrollera datum och '
          'tid på båda telefonerna.',
  };

  @override
  String toString() =>
      'HandoverException(${kind.name}): $message'
      '${detail == null ? '' : ' [$detail]'}';
}
