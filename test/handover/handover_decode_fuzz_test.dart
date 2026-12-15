// Tester: robustness of HandoverCodec.decode and HandoverService.preview
// (Issue #11, acceptance criterion 5).
//
// Whatever a QR scanner hands the app, decoding must either succeed or
// throw a HandoverException with a Swedish message: never another
// exception, never a crash or a hang.
import 'dart:convert';
import 'dart:io' show ZLibEncoder, gzip, zlib;
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/guide/step_list.dart';
import 'package:shelter/handover/handover.dart';
import 'package:shelter/storage/storage.dart';

import 'handover_fixtures.dart';

final _now = DateTime.utc(2026, 12, 14, 12);

/// Words that must never appear in a message shown to the user.
const _englishOrRaw = [
  'exception',
  'error',
  'format',
  'zlib',
  'base64',
  'json',
  'invalid',
  'unexpected',
  'filter',
  'bad ',
  'the ',
  'code is',
  'step',
  'null',
  'instance of',
];

/// Every outcome of decoding [text]: a payload, or a HandoverException.
/// Anything else fails the test, with the input in the reason.
HandoverPayload? _decodeSafely(String text, {DateTime? now}) {
  final sw = Stopwatch()..start();
  try {
    return HandoverCodec.decode(text, now: now ?? _now);
  } on HandoverException catch (e) {
    _expectSwedishMessage(e);
    return null;
  } catch (e, st) {
    fail(
      'decode threw ${e.runtimeType} (not HandoverException) for input '
      '${_show(text)}: $e\n$st',
    );
  } finally {
    // One decode must be quick, whatever the input.
    expect(
      sw.elapsedMilliseconds,
      lessThan(2000),
      reason: 'decode took ${sw.elapsedMilliseconds} ms on ${_show(text)}',
    );
  }
}

void _expectSwedishMessage(HandoverException e) {
  final m = e.message;
  expect(m, isNotEmpty);
  expect(m, HandoverException.messageFor(e.kind));
  final lower = m.toLowerCase();
  for (final w in _englishOrRaw) {
    expect(lower, isNot(contains(w)), reason: 'message "$m" contains "$w"');
  }
  if (e.detail != null && e.detail!.isNotEmpty) {
    expect(m, isNot(contains(e.detail!)));
  }
}

String _show(String s) =>
    s.length > 80
        ? '${jsonEncode(s.substring(0, 80))}... (${s.length})'
        : jsonEncode(s);

String _code(Object? json) => rawCode(json);

String _body(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

HandoverPayload _allSteps(StepList list) => HandoverPayload(
  libraryVersion: '2026.12.0',
  editionId: 'SR15',
  constructionYear: 1995,
  steps: [
    for (var i = 0; i < list.steps.length; i++)
      ProgressEntry(
        stepId: list.steps[i].id,
        doneAt: DateTime.utc(2026, 12, 13, 8).add(Duration(minutes: 97 * i)),
      ),
  ],
);

void main() {
  late StepList list;
  late String validCode;

  setUpAll(() {
    list = loadSr15();
    validCode = HandoverCodec.encode(_allSteps(list));
  });

  group('every error message', () {
    test('is Swedish, fixed per kind, and never contains raw detail', () {
      for (final kind in HandoverErrorKind.values) {
        final e = HandoverException(kind, 'FormatException: raw detail');
        _expectSwedishMessage(e);
        expect(e.message, isNot(contains('raw detail')));
      }
      // The messages differ, so the UI can tell them apart.
      expect(
        HandoverErrorKind.values.map(HandoverException.messageFor).toSet(),
        hasLength(HandoverErrorKind.values.length),
      );
    });
  });

  group('other QR contents', () {
    test('are rejected as not ours', () {
      for (final text in [
        '',
        ' ',
        '\n\r\t',
        'https://www.msb.se/skyddsrum',
        'http://example.com/?q=SR48H1:abc',
        'WIFI:S:Hemma;T:WPA;P:hemligt;;',
        'BEGIN:VCARD\nVERSION:3.0\nFN:Anna Andersson\nEND:VCARD',
        'MECARD:N:Andersson,Anna;TEL:0701234567;;',
        'geo:57.7089,11.9746',
        'tel:+46701234567',
        'mailto:a@b.se',
        'SMSTO:+4670:hej',
        '{"l":"2026.12.0","t":0,"s":[]}',
        '1234567890123',
        'sr48h1:eJyrVspRslJKS8wpTtVRKkktLlGyMjYyMrQAAMxZCGA',
        'SR48',
        'xSR48H1:abc',
        '\u{1F600}SR48H1:abc',
      ]) {
        expect(_decodeSafely(text), isNull, reason: _show(text));
        try {
          HandoverCodec.decode(text, now: _now);
        } on HandoverException catch (e) {
          expect(e.kind, HandoverErrorKind.wrongPrefix, reason: _show(text));
        }
      }
    });

    test('our prefix with garbage after it is rejected', () {
      for (final text in [
        'SR48H',
        'SR48H:',
        'SR48H1',
        'SR48H1:',
        'SR48H1:=',
        'SR48H1:A',
        'SR48H1:AA',
        'SR48H1:AAAA',
        'SR48H1:AAAAA',
        'SR48H1:!!!!',
        'SR48H1:eJ+/',
        'SR48H1:abc def',
        'SR48H1:åäö',
        'SR48H1:${'A' * 2940}',
        'SR48H1:${'_' * 100}',
        'SR48H1:${'-' * 101}',
        'SR48H1:SR48H1:${validCode.substring(7)}',
        'SR48H99999:abc',
        'SR48H-1:abc',
        'SR48H1.0:abc',
        'SR48H١:abc', // Arabic-Indic digit one
        'SR48H１:abc', // full-width digit one
        '${validCode}SR48H1:',
        '$validCode\u0000',
        '$validCode extra',
      ]) {
        expect(_decodeSafely(text), isNull, reason: _show(text));
      }
    });

    test('a code longer than any QR code is rejected fast', () {
      for (final text in [
        'SR48H1:${'A' * 1000000}',
        'SR48H1:${validCode.substring(7) * 50}',
        'SR48H${'1' * 100000}:x',
      ]) {
        expect(_decodeSafely(text), isNull);
      }
    });
  });

  group('damaged valid codes', () {
    test('every truncation is rejected or decodes to a valid payload', () {
      final original = HandoverCodec.decode(validCode, now: _now);
      var accepted = 0;
      for (var cut = 0; cut < validCode.length; cut++) {
        final p = _decodeSafely(validCode.substring(0, cut));
        if (p != null) {
          accepted++;
          // Dart's ZLibDecoder does not insist on the Adler-32 trailer, so a
          // cut inside it can pass. The content must then be unchanged.
          expect(p.steps, original.steps, reason: 'cut at $cut');
          expect(cut, greaterThanOrEqualTo(validCode.length - 8));
        }
      }
      expect(accepted, lessThanOrEqualTo(5));
    });

    test('every single-character substitution is handled', () {
      const alphabet =
          'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';
      final original = HandoverCodec.decode(validCode, now: _now);
      var accepted = 0;
      for (var i = 0; i < validCode.length; i++) {
        for (final c in [...alphabet.split(''), '+', '/', '=', ' ', '.']) {
          if (c == validCode[i]) continue;
          final flipped = validCode.replaceRange(i, i + 1, c);
          final p = _decodeSafely(flipped);
          if (p != null) {
            accepted++;
            // A flip that still decodes must not have changed the content
            // (it can only touch unused bits of the last character).
            expect(p.steps, original.steps, reason: 'flip at $i to $c');
            expect(p.libraryVersion, original.libraryVersion);
          }
        }
      }
      // Flips in the Adler-32 trailer pass too (see above), but never
      // with changed content.
      expect(accepted, lessThanOrEqualTo(64));
    });

    test('flipped bits in the compressed bytes are caught', () {
      final bytes = base64Url.decode(
        base64Url.normalize(validCode.substring(7)),
      );
      final original = HandoverCodec.decode(validCode, now: _now);
      for (var i = 0; i < bytes.length; i++) {
        for (var bit = 0; bit < 8; bit++) {
          final copy = [...bytes];
          copy[i] ^= 1 << bit;
          final p = _decodeSafely('SR48H1:${_body(copy)}');
          if (p != null) {
            expect(p.steps, original.steps, reason: 'byte $i bit $bit');
          }
        }
      }
    });
  });

  group('random input', () {
    test('random strings with and without our prefix', () {
      final r = Random(20261214);
      const b64 =
          'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';
      final sw = Stopwatch()..start();
      for (var i = 0; i < 4000; i++) {
        final len = r.nextInt(i.isEven ? 60 : 3000);
        final String body;
        switch (i % 4) {
          case 0: // any code unit, including lone surrogates
            body = String.fromCharCodes([
              for (var j = 0; j < len; j++) r.nextInt(0x10000),
            ]);
          case 1: // printable ASCII
            body = String.fromCharCodes([
              for (var j = 0; j < len; j++) 32 + r.nextInt(95),
            ]);
          default: // base64url alphabet
            body = [for (var j = 0; j < len; j++) b64[r.nextInt(64)]].join();
        }
        _decodeSafely(body);
        _decodeSafely('SR48H1:$body');
      }
      expect(sw.elapsed, lessThan(const Duration(seconds: 30)));
    });

    test('random bytes, compressed or not, behind a valid prefix', () {
      final r = Random(42);
      for (var i = 0; i < 2000; i++) {
        final bytes = [for (var j = 0; j < r.nextInt(400); j++) r.nextInt(256)];
        _decodeSafely('SR48H1:${_body(bytes)}');
        _decodeSafely('SR48H1:${_body(zlib.encode(bytes))}');
      }
    });

    test('random JSON values behind a valid zlib body', () {
      final r = Random(7);
      Object? junk(int depth) {
        switch (r.nextInt(depth > 4 ? 6 : 9)) {
          case 0:
            return null;
          case 1:
            return r.nextBool();
          case 2:
            return r.nextInt(1 << 32) - (1 << 31);
          case 3:
            return r.nextDouble() * 1e12;
          case 4:
            return String.fromCharCodes([
              for (var j = 0; j < r.nextInt(20); j++) 32 + r.nextInt(0x2000),
            ]);
          case 5:
            return 'sr15.pelare';
          case 6:
          case 7:
            return [for (var j = 0; j < r.nextInt(5); j++) junk(depth + 1)];
          default:
            return {
              for (final k in ['l', 'e', 'y', 't', 's', 'x'])
                if (r.nextBool()) k: junk(depth + 1),
            };
        }
      }

      for (var i = 0; i < 3000; i++) {
        final json = {
          'l': r.nextInt(4) == 0 ? junk(0) : '2026.12.0',
          if (r.nextBool()) 'e': r.nextInt(3) == 0 ? junk(0) : 'SR15',
          if (r.nextBool()) 'y': r.nextInt(3) == 0 ? junk(0) : 1995,
          't': r.nextInt(4) == 0 ? junk(0) : 1797000000,
          's':
              r.nextInt(3) == 0
                  ? junk(0)
                  : [
                    for (var j = 0; j < r.nextInt(6); j++)
                      r.nextInt(3) == 0
                          ? junk(1)
                          : [
                            r.nextInt(3) == 0 ? junk(2) : list.steps[j].id,
                            r.nextInt(3) == 0 ? junk(2) : j * 60,
                          ],
                  ],
        };
        _decodeSafely(_code(json));
      }
    });
  });

  group('hostile payloads', () {
    test('zip bombs stop at the size limit, quickly', () {
      final bombs = <String>[
        // 64 KiB + 1 of spaces around valid JSON.
        'SR48H1:${_body(zlib.encode(utf8.encode('${' ' * (64 * 1024)}{"l":"x","t":0,"s":[]}')))}',
        // As much as fits in a QR code, all zeros.
        'SR48H1:${_body(ZLibEncoder(level: 9).convert(List.filled(2000000, 0)))}',
        // A gzip stream (the decoder also accepts gzip).
        'SR48H1:${_body(gzip.encode(List.filled(2000000, 32)))}',
        // A huge string inside otherwise valid JSON.
        'SR48H1:${_body(zlib.encode(utf8.encode('{"l":"${'a' * 200000}","t":0,"s":[]}')))}',
      ];
      for (final bomb in bombs) {
        expect(bomb.length, lessThanOrEqualTo(HandoverCodec.maxEncodedLength));
        final sw = Stopwatch()..start();
        expect(
          () => HandoverCodec.decode(bomb, now: _now),
          throwsA(
            isA<HandoverException>().having(
              (e) => e.kind,
              'kind',
              HandoverErrorKind.tooLarge,
            ),
          ),
        );
        expect(sw.elapsedMilliseconds, lessThan(1000));
      }
    });

    test('just under the inflate limit still decodes', () {
      final json = '{"l":"x","t":0,"s":[]}';
      final padded = '${' ' * (64 * 1024 - json.length)}$json';
      expect(utf8.encode(padded).length, 64 * 1024);
      final p = _decodeSafely(
        'SR48H1:${_body(zlib.encode(utf8.encode(padded)))}',
      );
      expect(p, isNotNull);
    });

    test('step counts around the limit', () {
      List<List<Object>> steps(int n) => [
        for (var i = 0; i < n; i++) ['s$i', i],
      ];
      final at500 = _decodeSafely(_code({'l': 'x', 't': 0, 's': steps(500)}));
      expect(at500!.steps, hasLength(500));

      for (final n in [501, 5000, 20000]) {
        final code = _code({'l': 'x', 't': 0, 's': steps(n)});
        if (code.length > HandoverCodec.maxEncodedLength) continue;
        expect(
          () => HandoverCodec.decode(code, now: _now),
          throwsA(isA<HandoverException>()),
        );
      }
      // Many identical tiny entries compress well: still refused.
      final same = _code({
        'l': 'x',
        't': 0,
        's': List.filled(10000, ['a', 0]),
      });
      expect(same.length, lessThan(HandoverCodec.maxEncodedLength));
      expect(_decodeSafely(same), isNull);
    });

    test('deeply nested JSON does not overflow the stack', () {
      for (final depth in [1000, 10000, 30000]) {
        final nested = '${'[' * depth}${']' * depth}';
        for (final json in [
          nested,
          '{"l":"x","t":0,"s":$nested}',
          '{"l":"x","t":0,"s":[[$nested,0]]}',
          '{"l":$nested,"t":0,"s":[]}',
          '{"l":"x","t":0,"s":[["a",$nested]]}',
          '{"l":"x","t":${'{"a":' * (depth ~/ 6)}1${'}' * (depth ~/ 6)},"s":[]}',
        ]) {
          final code = 'SR48H1:${_body(zlib.encode(utf8.encode(json)))}';
          expect(_decodeSafely(code), isNull);
        }
      }
    });

    test('unicode ids are kept as data or rejected, never crash', () {
      for (final id in [
        'sr15.pelare\u0000',
        '\u0000',
        '​', // zero-width space: not trimmed by Dart
        '\u{1F6E1}\u{FE0F}',
        'ä' * 128,
        '\u{1F600}' * 64, // 128 UTF-16 units
        '\u{1F600}' * 65, // 130 UTF-16 units
        'עברית',
        'é',
        '\ud800', // lone surrogate in the JSON text
        '../../etc/passwd',
        "sr15.pelare'; DROP TABLE progress; --",
        '<script>alert(1)</script>',
      ]) {
        final p = _decodeSafely(
          _code({
            'l': 'x',
            't': 0,
            's': [
              [id, 0],
            ],
          }),
        );
        if (p != null) expect(p.steps.single.stepId, id);
      }
    });

    test('offsets and base times of every odd kind', () {
      final odd = <Object?>[
        -1,
        -9223372036854775807,
        1.5,
        1.0,
        1e20,
        '10',
        null,
        true,
        <Object?>[],
        <String, Object?>{},
        9007199254740993,
        9223372036854775807,
        4102444800,
        4102444801,
      ];
      for (final v in odd) {
        _decodeSafely(
          _code({
            'l': 'x',
            't': v,
            's': [
              ['sr15.pelare', 0],
            ],
          }),
        );
        _decodeSafely(
          _code({
            'l': 'x',
            't': 0,
            's': [
              ['sr15.pelare', v],
            ],
          }),
        );
        _decodeSafely(_code({'l': 'x', 't': v, 's': <Object?>[]}));
        _decodeSafely(_code({'l': 'x', 't': 0, 'y': v, 's': <Object?>[]}));
        _decodeSafely(_code({'l': v, 't': 0, 's': <Object?>[]}));
        _decodeSafely(_code({'l': 'x', 'e': v, 't': 0, 's': <Object?>[]}));
      }
      // Literal numbers the JSON parser can't hold in an int.
      for (final number in [
        '99999999999999999999999',
        '-99999999999999999999999',
        '1e400',
        '-0',
        '0e0',
      ]) {
        final json = '{"l":"x","t":$number,"s":[["sr15.pelare",$number]]}';
        _decodeSafely('SR48H1:${_body(zlib.encode(utf8.encode(json)))}');
      }
    });

    test('a non-int base time is corrupt', () {
      for (final t in [1797000000.0, '1797000000', null, -1]) {
        expect(
          () => HandoverCodec.decode(
            _code({
              'l': 'x',
              't': t,
              's': [
                ['sr15.pelare', 0],
              ],
            }),
            now: _now,
          ),
          throwsA(
            isA<HandoverException>().having(
              (e) => e.kind,
              'kind',
              HandoverErrorKind.corrupt,
            ),
          ),
          reason: 't = $t',
        );
      }
    });

    test('bad UTF-8 and a byte order mark inside the body', () {
      for (final bytes in [
        [0xff, 0xfe, 0xfd],
        [0xc3],
        [0xef, 0xbb, 0xbf, ...utf8.encode('{"l":"x","t":0,"s":[]}')],
        [0xed, 0xa0, 0x80], // encoded surrogate
      ]) {
        _decodeSafely('SR48H1:${_body(zlib.encode(bytes))}');
      }
    });
  });

  group('through HandoverService.preview', () {
    test('only HandoverException escapes, and nothing is written', () {
      final db = ShelterDatabase.openInMemory(clock: () => _now);
      addTearDown(db.close);
      db.progress.markDone(list.steps.first.id, at: _now);
      final before = db.progress.all();
      final service = HandoverService(
        database: db,
        stepList: list,
        libraryVersion: '2026.12.0',
        clock: () => _now,
      );
      final r = Random(3);
      final inputs = [
        'https://example.com',
        'SR48H1:',
        validCode.substring(0, validCode.length ~/ 2),
        for (var i = 0; i < 300; i++)
          'SR48H1:${_body([for (var j = 0; j < 50; j++) r.nextInt(256)])}',
        _code({
          'l': 'x',
          't': 0,
          's': [
            ['\u0000', 0],
            ['x' * 128, 1],
          ],
        }),
      ];
      for (final text in inputs) {
        try {
          service.preview(text);
        } on HandoverException catch (e) {
          _expectSwedishMessage(e);
        } catch (e) {
          fail('preview threw ${e.runtimeType} for ${_show(text)}: $e');
        }
      }
      expect(db.progress.all(), before);
    });
  });
}
