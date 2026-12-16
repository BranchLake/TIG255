import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/diagnostics/log_sanitizer.dart';

void main() {
  const r = LogSanitizer.redacted;

  test('removes Google API keys', () {
    final out = LogSanitizer.clean(
      'HTTP 400 from https://x.googleapis.com/v1/m?alt=sse '
      'using AIzaSyA1b2C3d4E5f6G7h8I9j0KlMnOpQrStUv',
    );
    expect(out, isNot(contains('AIzaSy')));
    expect(out, contains(r));
  });

  test('removes sk- keys and Bearer tokens', () {
    final out = LogSanitizer.clean(
      'key sk-proj-abcDEF1234567890 header Authorization: Bearer ya29.a0Af-xyz',
    );
    expect(out, isNot(contains('abcDEF1234567890')));
    expect(out, isNot(contains('ya29')));
    expect(out, contains('Bearer $r'));
  });

  test('removes Groq API keys', () {
    final out = LogSanitizer.clean(
      'Groq rejected gsk_AbCdEf0123456789GhIjKlMnOpQrStUvWxYz01234567 (401)',
    );
    expect(out, isNot(contains('gsk_')));
    expect(out, isNot(contains('AbCdEf0123456789')));
    expect(out, contains(r));
    expect(out, contains('(401)'));
  });

  test('removes key= query parameters and api key fields', () {
    final out = LogSanitizer.clean(
      'GET https://h/v1beta/models?key=secret123&alt=sse '
      '{"api_key": "hemligt"} x-goog-api-key: abc999',
    );
    expect(out, contains('?key=$r&alt=sse'));
    expect(out, isNot(contains('secret123')));
    expect(out, isNot(contains('hemligt')));
    expect(out, isNot(contains('abc999')));
  });

  test('removes long quoted free text, keeps short technical strings', () {
    final question = 'Hur många liter vatten behöver vi per person i skyddsrummet '
        'under två dygn';
    final out = LogSanitizer.clean(
      'FormatException: bad reply "$question" at "pos"',
    );
    expect(out, isNot(contains('liter vatten')));
    expect(out, contains('[text borttagen, ${question.length} tecken]'));
    expect(out, contains('"pos"'));
  });

  test('cuts long messages', () {
    final out = LogSanitizer.clean('a' * 2000, maxLength: 100);
    expect(out.length, lessThan(160));
    expect(out, contains('[förkortad, 1900 tecken till]'));
  });

  test('keeps ordinary technical messages as they are', () {
    const msg = 'PlatformException(ENGINE_FAILED, GPU backend failed, null)';
    expect(LogSanitizer.clean(msg), msg);
  });

  test('stack traces are capped and cleaned', () {
    final stack = StackTrace.fromString(
      [for (var i = 0; i < 50; i++) '#$i f (u?key=abc$i)'].join('\n'),
    );
    final out = LogSanitizer.stack(stack, maxLines: 5);
    expect(out.split('\n'), hasLength(6));
    expect(out, contains('45 rader till'));
    expect(out, isNot(contains('abc1')));
  });
}
