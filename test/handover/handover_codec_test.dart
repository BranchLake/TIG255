import 'dart:convert';
import 'dart:io' show zlib;

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/handover/handover.dart';
import 'package:shelter/storage/storage.dart';

import 'handover_fixtures.dart';

void main() {
  final now = DateTime.utc(2026, 12, 14, 12);
  final start = DateTime.utc(2026, 12, 13, 8);

  HandoverPayload allStepsDone() {
    final steps = loadSr15().steps;
    return HandoverPayload(
      libraryVersion: '2026.12.0',
      editionId: 'SR15',
      constructionYear: 1995,
      steps: [
        for (var i = 0; i < steps.length; i++)
          ProgressEntry(
            stepId: steps[i].id,
            doneAt: start.add(Duration(minutes: 157 * i, seconds: 13 * i)),
          ),
      ],
    );
  }

  Matcher throwsHandover(HandoverErrorKind kind, String message) => throwsA(
    isA<HandoverException>()
        .having((e) => e.kind, 'kind', kind)
        .having((e) => e.message, 'message', message),
  );

  group('encode and decode', () {
    test('round trip keeps every field', () {
      final payload = allStepsDone();
      final code = HandoverCodec.encode(payload, now: now.add(const Duration(days: 2)));
      expect(code, startsWith('SR48H1:'));
      expect(code, matches(RegExp(r'^SR48H1:[A-Za-z0-9_-]+$')));

      final back = HandoverCodec.decode(code, now: now);
      expect(back.libraryVersion, '2026.12.0');
      expect(back.editionId, 'SR15');
      expect(back.constructionYear, 1995);
      expect(back.steps, payload.steps);
    });

    test('edition and year are optional', () {
      final code = HandoverCodec.encode(
        HandoverPayload(libraryVersion: '2026.12.0', steps: const []),
      );
      final back = HandoverCodec.decode(code, now: now);
      expect(back.editionId, isNull);
      expect(back.constructionYear, isNull);
      expect(back.steps, isEmpty);
    });

    test('times survive at second precision, in UTC', () {
      // 12:34:56.789 local-offset time: only whole seconds go over.
      final local = DateTime.fromMillisecondsSinceEpoch(
        DateTime.utc(2026, 12, 13, 12, 34, 56, 789).millisecondsSinceEpoch,
      );
      final code = HandoverCodec.encode(
        HandoverPayload(
          libraryVersion: '2026.12.0',
          steps: [ProgressEntry(stepId: 'sr15.pelare', doneAt: local)],
        ),
      );
      final doneAt = HandoverCodec.decode(code, now: now).steps.single.doneAt;
      expect(doneAt.isUtc, isTrue);
      expect(doneAt, DateTime.utc(2026, 12, 13, 12, 34, 56));
    });

    test('surrounding whitespace from a scanner is ignored', () {
      final code = HandoverCodec.encode(allStepsDone());
      expect(HandoverCodec.decode(' $code\n', now: now).steps, hasLength(18));
    });

    test('encode refuses duplicate step ids', () {
      final e = ProgressEntry(stepId: 'sr15.pelare', doneAt: start);
      expect(
        () => HandoverCodec.encode(
          HandoverPayload(libraryVersion: 'x', steps: [e, e]),
        ),
        throwsArgumentError,
      );
    });
  });

  group('size', () {
    test('all 18 SR 15 steps done fit in a robust QR code', () {
      final code = HandoverCodec.encode(allStepsDone());
      // The same JSON without compression, as `SR48H1:<json>` would be.
      final json = utf8.decode(
        zlib.decode(base64Url.decode(base64Url.normalize(code.substring(7)))),
      );
      final plain = 'SR48H1:$json'.length;
      // ignore: avoid_print
      print(
        'Handover code, 18 steps: ${code.length} characters '
        '(uncompressed: $plain).',
      );
      // 504 bytes fit a QR code of version 17 (85 x 85 modules) at error
      // correction level M.
      expect(code.length, lessThanOrEqualTo(504));
      expect(code.length, lessThan(plain * 3 ~/ 4));
    });
  });

  group('decode errors', () {
    test('wrong prefix', () {
      for (final text in ['', 'https://example.com', 'sr48h1:abc', 'X']) {
        expect(
          () => HandoverCodec.decode(text, now: now),
          throwsHandover(
            HandoverErrorKind.wrongPrefix,
            'Koden kommer inte från Skyddsrum 48h.',
          ),
          reason: text,
        );
      }
    });

    test('unknown format version', () {
      for (final version in [0, 2, 99]) {
        expect(
          () => HandoverCodec.decode(
            rawCode({'l': 'x', 't': 0, 's': []}, version: version),
            now: now,
          ),
          throwsHandover(
            HandoverErrorKind.unsupportedVersion,
            'Koden kommer från en annan version av Skyddsrum 48h. Uppdatera '
                'appen på båda telefonerna och försök igen.',
          ),
        );
      }
    });

    const corrupt = 'Koden är skadad eller ofullständig.';

    test('no version or no body', () {
      for (final text in ['SR48H', 'SR48H:', 'SR48Hx:abc', 'SR48H1:']) {
        expect(
          () => HandoverCodec.decode(text, now: now),
          throwsHandover(HandoverErrorKind.corrupt, corrupt),
          reason: text,
        );
      }
    });

    test('bad base64', () {
      for (final body in ['abc+/', 'a b', 'å', 'abcde']) {
        expect(
          () => HandoverCodec.decode('SR48H1:$body', now: now),
          throwsHandover(HandoverErrorKind.corrupt, corrupt),
          reason: body,
        );
      }
    });

    test('valid base64 that is not zlib data', () {
      final body = base64Url.encode(utf8.encode('{"l":"x"}'));
      expect(
        () => HandoverCodec.decode('SR48H1:$body', now: now),
        throwsHandover(HandoverErrorKind.corrupt, corrupt),
      );
    });

    test('truncated code', () {
      final code = HandoverCodec.encode(allStepsDone());
      for (final cut in [8, 40, code.length ~/ 2, code.length - 12]) {
        expect(
          () => HandoverCodec.decode(code.substring(0, cut), now: now),
          throwsHandover(HandoverErrorKind.corrupt, corrupt),
          reason: 'cut at $cut',
        );
      }
    });

    test('bad JSON and bad UTF-8', () {
      for (final bytes in [
        utf8.encode('{"l": '),
        utf8.encode('not json'),
        [0xff, 0xfe, 0x7b],
      ]) {
        expect(
          () => HandoverCodec.decode('SR48H1:${packBody(bytes)}', now: now),
          throwsHandover(HandoverErrorKind.corrupt, corrupt),
        );
      }
    });

    test('missing or wrongly typed fields', () {
      final good = {
        'l': '2026.12.0',
        'e': 'SR15',
        'y': 1995,
        't': 1797000000,
        's': [
          ['sr15.pelare', 5],
        ],
      };
      final cases = <String, Object?>{
        'root is a list': [good],
        'root is null': null,
        'no l': {...good}..remove('l'),
        'empty l': {...good, 'l': ' '},
        'l is a number': {...good, 'l': 2026},
        'e is a number': {...good, 'e': 15},
        'empty e': {...good, 'e': ''},
        'y is text': {...good, 'y': '1995'},
        'y too early': {...good, 'y': 1900},
        'y far ahead': {...good, 'y': 3000},
        'no t': {...good}..remove('t'),
        't negative': {...good, 't': -1},
        't is a double': {...good, 't': 1.5},
        'no s': {...good}..remove('s'),
        's is a map': {...good, 's': {'sr15.pelare': 5}},
        'step is a string': {
          ...good,
          's': ['sr15.pelare'],
        },
        'step has 3 items': {
          ...good,
          's': [
            ['sr15.pelare', 5, 6],
          ],
        },
        'step id is a number': {
          ...good,
          's': [
            [15, 5],
          ],
        },
        'empty step id': {
          ...good,
          's': [
            ['', 5],
          ],
        },
        'negative offset': {
          ...good,
          's': [
            ['sr15.pelare', -5],
          ],
        },
        'offset is text': {
          ...good,
          's': [
            ['sr15.pelare', '5'],
          ],
        },
      };
      for (final MapEntry(:key, :value) in cases.entries) {
        expect(
          () => HandoverCodec.decode(rawCode(value), now: now),
          throwsHandover(HandoverErrorKind.corrupt, corrupt),
          reason: key,
        );
      }
      // The good one itself decodes.
      expect(HandoverCodec.decode(rawCode(good), now: now).steps, hasLength(1));
    });

    test('duplicate step ids', () {
      expect(
        () => HandoverCodec.decode(
          rawCode({
            'l': 'x',
            't': 1797000000,
            's': [
              ['sr15.pelare', 0],
              ['sr15.elcentral', 1],
              ['sr15.pelare', 2],
            ],
          }),
          now: now,
        ),
        throwsHandover(
          HandoverErrorKind.duplicateStep,
          'Koden innehåller samma steg mer än en gång.',
        ),
      );
    });

    test('timestamps more than one day in the future', () {
      const message =
          'Koden innehåller tider som ligger i framtiden. Kontrollera datum '
          'och tid på båda telefonerna.';
      final nowSeconds = now.millisecondsSinceEpoch ~/ 1000;
      Map<String, Object?> at(int t, int offset) => {
        'l': 'x',
        't': t,
        's': [
          ['sr15.pelare', offset],
        ],
      };
      // Exactly one day ahead is still accepted (clock skew).
      expect(
        HandoverCodec.decode(rawCode(at(nowSeconds, 86400)), now: now).steps,
        hasLength(1),
      );
      for (final (t, offset) in [
        (nowSeconds, 86401),
        (nowSeconds + 86401, 0),
        (0, 9000000000),
        (9007199254740991, 9007199254740991),
      ]) {
        expect(
          () => HandoverCodec.decode(rawCode(at(t, offset)), now: now),
          throwsHandover(HandoverErrorKind.futureTimestamp, message),
          reason: '$t + $offset',
        );
      }
    });

    const tooLarge = 'Koden är för stor för att komma från Skyddsrum 48h.';

    test('longer than any QR code', () {
      final text = 'SR48H1:${'A' * HandoverCodec.maxEncodedLength}';
      expect(
        () => HandoverCodec.decode(text, now: now),
        throwsHandover(HandoverErrorKind.tooLarge, tooLarge),
      );
    });

    test('inflates past the size limit (zip bomb)', () {
      final bomb = utf8.encode(
        '{"l":"${'x' * (HandoverCodec.maxJsonBytes + 10)}"}',
      );
      final code = 'SR48H1:${packBody(bomb)}';
      expect(code.length, lessThan(HandoverCodec.maxEncodedLength));
      expect(
        () => HandoverCodec.decode(code, now: now),
        throwsHandover(HandoverErrorKind.tooLarge, tooLarge),
      );
    });

    test('too many steps', () {
      final json = {
        'l': 'x',
        't': 1797000000,
        // Same entry repeated: compresses well, so only the step count
        // trips the limit.
        's': [
          for (var i = 0; i <= HandoverCodec.maxSteps; i++) ['a', 0],
        ],
      };
      final code = rawCode(json);
      expect(code.length, lessThan(HandoverCodec.maxEncodedLength));
      expect(
        () => HandoverCodec.decode(code, now: now),
        throwsA(
          isA<HandoverException>()
              .having((e) => e.kind, 'kind', HandoverErrorKind.tooLarge)
              .having((e) => e.message, 'message', tooLarge)
              .having((e) => e.detail, 'detail', contains('steps')),
        ),
      );
    });

    test('absurdly long ids', () {
      final long = 'x' * (HandoverCodec.maxIdLength + 1);
      for (final json in [
        {'l': long, 't': 0, 's': []},
        {
          'l': 'x',
          't': 0,
          's': [
            [long, 0],
          ],
        },
      ]) {
        expect(
          () => HandoverCodec.decode(rawCode(json), now: now),
          throwsHandover(HandoverErrorKind.tooLarge, tooLarge),
        );
      }
    });

    test('random garbage never throws anything but HandoverException', () {
      final code = HandoverCodec.encode(allStepsDone());
      final chars = code.split('');
      for (var i = 7; i < chars.length; i += 7) {
        final flipped = [...chars]..[i] = chars[i] == 'A' ? 'B' : 'A';
        try {
          HandoverCodec.decode(flipped.join(), now: now);
        } on HandoverException {
          // Expected for most flips.
        }
      }
    });
  });
}
