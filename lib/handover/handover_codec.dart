/// The QR handover string format (README §8, Issue #11).
///
/// ## Format, version 1
///
/// ```text
/// SR48H1:<base64url(zlib(utf8(json)))>
/// ```
///
/// - `SR48H` is the app prefix, `1` the format version, then `:`.
/// - The body is base64url without `=` padding, of zlib data (level 9; zlib
///   rather than raw deflate for its Adler-32 checksum), of compact UTF-8
///   JSON:
///
///   ```json
///   {"l":"2026.12.0","e":"SR15","y":1995,"t":1797000000,
///    "s":[["sr15.tomning",0],["sr15.fredsinredning",9534]]}
///   ```
///
///   | key | meaning | required |
///   |-----|---------|----------|
///   | `l` | library version of the sender | yes |
///   | `e` | edition id from the sender's profile | no |
///   | `y` | construction year from the sender's profile | no |
///   | `t` | base time: the earliest doneAt, epoch seconds UTC (0 if no steps) | yes |
///   | `s` | done library steps as `[id, seconds after t]`, guide order | yes |
///
/// Only library steps go in (README §2): never AI detail steps or notes.
/// Times keep whole seconds only.
///
/// With all 18 SR 15 steps done the string is about 450 characters, against
/// about 640 without compression: a QR code of version 17 (85 x 85 modules)
/// instead of version 21 (101 x 101) at error correction level M. The test
/// `test/handover/handover_codec_test.dart` measures it and keeps it at or
/// under 504 characters (version 17, level M).
library;

import 'dart:convert';
import 'dart:io' show ZLibDecoder, ZLibEncoder;
import 'dart:typed_data' show BytesBuilder;

import '../storage/storage.dart' show ProgressEntry;
import 'handover_errors.dart';

/// The app prefix every handover code starts with.
const handoverPrefix = 'SR48H';

/// The format version this app writes and reads.
const handoverFormatVersion = 1;

/// What one phone hands over to another.
class HandoverPayload {
  HandoverPayload({
    required this.libraryVersion,
    this.editionId,
    this.constructionYear,
    required List<ProgressEntry> steps,
  }) : steps = List.unmodifiable(steps);

  /// The sender's library version, e.g. `2026.12.0`.
  final String libraryVersion;

  /// The sender's edition, e.g. `SR15`, if set in its profile.
  final String? editionId;

  /// The sender's construction year, if set in its profile.
  final int? constructionYear;

  /// Done library steps with doneAt in UTC (whole seconds after a round
  /// trip). Ids are unique.
  final List<ProgressEntry> steps;
}

/// Encodes and decodes handover strings. Pure Dart; no Flutter.
abstract final class HandoverCodec {
  /// Byte capacity of the largest QR code (version 40, level L). A longer
  /// string can't have come from a QR code.
  static const maxEncodedLength = 2953;

  /// Limit for the inflated JSON, against zip bombs.
  static const maxJsonBytes = 64 * 1024;

  /// Limit for the number of steps.
  static const maxSteps = 500;

  /// Limit for step ids, the library version and the edition id.
  static const maxIdLength = 128;

  /// How far in the future (by the receiver's clock) a doneAt may be.
  static const futureTolerance = Duration(days: 1);

  /// The first year a construction year may have (the first shelter rules).
  static const firstConstructionYear = 1938;

  // 2100-01-01. Keeps `t + offset` far from integer overflow.
  static const _maxEpochSeconds = 4102444800;

  static final _shape = RegExp(r'^SR48H([0-9]{1,4}):(.*)$', dotAll: true);
  static final _base64Url = RegExp(r'^[A-Za-z0-9_-]+$');

  /// Encodes [payload]. Throws [ArgumentError] if it has duplicate or empty
  /// step ids, or if the result would not fit in a QR code.
  ///
  /// So that [decode] always accepts what this writes, a doneAt before 1970
  /// or after [now] (the sender's clock, default the current time) is
  /// clamped into that range, and a construction year outside what
  /// [decode] accepts is left out.
  static String encode(HandoverPayload payload, {DateTime? now}) {
    final nowSeconds = (now ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000;
    final nowYear = (now ?? DateTime.now()).toUtc().year;
    final ids = <String>{};
    for (final e in payload.steps) {
      if (e.stepId.isEmpty || !ids.add(e.stepId)) {
        throw ArgumentError.value(e.stepId, 'payload', 'bad or duplicate id');
      }
    }
    final seconds = [
      for (final e in payload.steps)
        (e.doneAt.millisecondsSinceEpoch ~/ 1000).clamp(
          0,
          nowSeconds < 0 ? 0 : nowSeconds,
        ),
    ];
    final year = payload.constructionYear;
    final yearOk =
        year != null && year >= firstConstructionYear && year <= nowYear + 1;
    final base = seconds.isEmpty
        ? 0
        : seconds.reduce((a, b) => a < b ? a : b);
    final json = jsonEncode({
      'l': payload.libraryVersion,
      'e': ?payload.editionId,
      'y': ?(yearOk ? year : null),
      't': base,
      's': [
        for (var i = 0; i < payload.steps.length; i++)
          [payload.steps[i].stepId, seconds[i] - base],
      ],
    });
    final compressed = ZLibEncoder(level: 9).convert(utf8.encode(json));
    final body = base64Url.encode(compressed).replaceAll('=', '');
    final text = '$handoverPrefix$handoverFormatVersion:$body';
    if (text.length > maxEncodedLength) {
      throw ArgumentError.value(
        payload,
        'payload',
        'encodes to ${text.length} characters, more than $maxEncodedLength',
      );
    }
    return text;
  }

  /// Decodes a scanned string. [now] is the receiver's clock (defaults to
  /// the current time) for the future-timestamp check.
  ///
  /// Throws [HandoverException] on any bad input; never anything else.
  static HandoverPayload decode(String text, {DateTime? now}) {
    final trimmed = text.trim();
    if (!trimmed.startsWith(handoverPrefix)) {
      throw const HandoverException(HandoverErrorKind.wrongPrefix);
    }
    if (trimmed.length > maxEncodedLength) {
      throw HandoverException(
        HandoverErrorKind.tooLarge,
        '${trimmed.length} characters',
      );
    }
    final match = _shape.firstMatch(trimmed);
    if (match == null) {
      throw const HandoverException(
        HandoverErrorKind.corrupt,
        'no format version',
      );
    }
    final version = int.parse(match.group(1)!);
    if (version != handoverFormatVersion) {
      throw HandoverException(
        HandoverErrorKind.unsupportedVersion,
        'format version $version',
      );
    }
    final json = _inflate(match.group(2)!);
    return _fromJson(json, (now ?? DateTime.now()).toUtc());
  }

  static Object? _inflate(String body) {
    if (!_base64Url.hasMatch(body)) {
      throw const HandoverException(HandoverErrorKind.corrupt, 'not base64url');
    }
    final List<int> compressed;
    try {
      compressed = base64Url.decode(base64Url.normalize(body));
    } on FormatException catch (e) {
      throw HandoverException(HandoverErrorKind.corrupt, e.message);
    }
    final out = _LimitedSink(maxJsonBytes);
    try {
      final sink = ZLibDecoder().startChunkedConversion(out);
      sink.add(compressed);
      sink.close();
    } on HandoverException {
      rethrow;
    } on Object catch (e) {
      throw HandoverException(HandoverErrorKind.corrupt, 'zlib: $e');
    }
    try {
      return jsonDecode(utf8.decode(out.bytes));
    } on FormatException catch (e) {
      throw HandoverException(HandoverErrorKind.corrupt, e.message);
    }
  }

  static HandoverPayload _fromJson(Object? json, DateTime now) {
    if (json is! Map<String, Object?>) _corrupt('root is not an object');

    final library = json['l'];
    if (library is! String || library.trim().isEmpty) _corrupt('no "l"');
    _checkLength(library, 'l');

    final edition = json['e'];
    if (edition != null && (edition is! String || edition.trim().isEmpty)) {
      _corrupt('bad "e"');
    }
    if (edition is String) _checkLength(edition, 'e');

    final year = json['y'];
    if (year != null &&
        (year is! int ||
            year < firstConstructionYear ||
            year > now.year + 1)) {
      _corrupt('bad "y"');
    }

    final base = json['t'];
    if (base is! int || base < 0) _corrupt('bad "t"');

    final list = json['s'];
    if (list is! List<Object?>) _corrupt('no "s"');
    if (list.length > maxSteps) {
      throw HandoverException(
        HandoverErrorKind.tooLarge,
        '${list.length} steps',
      );
    }

    final latest = now.add(futureTolerance);
    final seen = <String>{};
    final steps = <ProgressEntry>[];
    for (final item in list) {
      if (item is! List<Object?> || item.length != 2) _corrupt('bad step');
      final [id, offset] = item;
      if (id is! String || id.trim().isEmpty) _corrupt('bad step id');
      _checkLength(id, 'step id');
      if (offset is! int || offset < 0) _corrupt('bad offset for $id');
      if (!seen.add(id)) {
        throw HandoverException(HandoverErrorKind.duplicateStep, id);
      }
      if (base > _maxEpochSeconds || offset > _maxEpochSeconds) {
        throw HandoverException(HandoverErrorKind.futureTimestamp, id);
      }
      final doneAt = DateTime.fromMillisecondsSinceEpoch(
        (base + offset) * 1000,
        isUtc: true,
      );
      if (doneAt.isAfter(latest)) {
        throw HandoverException(HandoverErrorKind.futureTimestamp, id);
      }
      steps.add(ProgressEntry(stepId: id, doneAt: doneAt));
    }

    return HandoverPayload(
      libraryVersion: library,
      editionId: edition as String?,
      constructionYear: year as int?,
      steps: steps,
    );
  }

  static void _checkLength(String value, String field) {
    if (value.length > maxIdLength) {
      throw HandoverException(HandoverErrorKind.tooLarge, '"$field" too long');
    }
  }

  static Never _corrupt(String detail) =>
      throw HandoverException(HandoverErrorKind.corrupt, detail);
}

/// Collects inflated bytes and stops as soon as there are too many.
class _LimitedSink implements Sink<List<int>> {
  _LimitedSink(this._limit);

  final int _limit;
  final _builder = BytesBuilder(copy: true);

  List<int> get bytes => _builder.toBytes();

  @override
  void add(List<int> chunk) {
    if (_builder.length + chunk.length > _limit) {
      throw HandoverException(
        HandoverErrorKind.tooLarge,
        'inflates to more than $_limit bytes',
      );
    }
    _builder.add(chunk);
  }

  @override
  void close() {}
}
