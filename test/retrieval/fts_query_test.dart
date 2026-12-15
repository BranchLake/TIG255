import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/retrieval/fts_query.dart';

void main() {
  String? all(String q) => FtsQuery.parse(q).allTermsExpression;
  String? any(String q) => FtsQuery.parse(q).anyTermExpression;

  test('words become quoted prefix phrases, lower-cased', () {
    expect(all('Vattenkärl'), '"vattenkärl"*');
    expect(all('gastät dörr'), '"gastät"* AND "dörr"*');
    expect(any('gastät dörr'), '"gastät"* OR "dörr"*');
    expect(any('vattenkärl'), isNull);
  });

  test('å, ä and ö are kept', () {
    expect(all('ÖVERTRYCKSVENTIL Åtgärd'), '"övertrycksventil"* AND "åtgärd"*');
  });

  test('section references are exact phrases and listed', () {
    final q = FtsQuery.parse('Vad säger SR15:7:41 och 9:31a?');
    expect(q.references, ['sr15:7:41', '9:31a']);
    expect(q.allTermsExpression, '"säger"* AND "sr15:7:41" AND "9:31a"');
    expect(all('7:41'), '"7:41"');
    expect(all('(4:14:03).'), '"4:14:03"');
    expect(
      FtsQuery.parse('MCF0197:iordningstallande:in-och-utrymningsvagar')
          .references,
      ['mcf0197:iordningstallande:in-och-utrymningsvagar'],
    );
  });

  test('numbers and short words are exact, not prefixes', () {
    expect(all('48 timmar'), '"48" AND "timmar"*');
    expect(all('el'), '"el"');
  });

  test('stop words are dropped, unless the query is only stop words', () {
    expect(all('förvaring av utrustning'), '"förvaring"* AND "utrustning"*');
    expect(all('hur ska jag'), '"hur"* AND "ska"* AND "jag"*');
    expect(any('och i'), '"och"* OR "i"');
  });

  test('FTS5 syntax in user text is neutralised', () {
    for (final input in [
      'AND',
      'OR NOT',
      'NEAR(a b)',
      'text:dörr',
      '"dörr',
      'dörr*',
      '^start',
      'a + b',
      "'; DROP TABLE chunks; --",
      '{text section_id}: x',
    ]) {
      final e = FtsQuery.parse(input).allTermsExpression;
      expect(e, isNotNull, reason: input);
      // Every token is a quoted phrase, optionally followed by '*'.
      expect(
        RegExp(r'^"[^"]+"\*?( AND "[^"]+"\*?)*$').hasMatch(e!),
        isTrue,
        reason: '$input → $e',
      );
    }
  });

  test('empty and punctuation-only input gives no query', () {
    for (final input in [
      '',
      '   ',
      '\n\t',
      '?!.,',
      '"""',
      '***',
      '::',
      '— –',
    ]) {
      final q = FtsQuery.parse(input);
      expect(q.isEmpty, isTrue, reason: input);
      expect(q.allTermsExpression, isNull);
      expect(q.anyTermExpression, isNull);
    }
  });

  test('long input is capped and duplicates removed', () {
    final words = List.generate(500, (i) => 'ord$i').join(' ');
    expect(FtsQuery.parse(words).tokens, hasLength(FtsQuery.maxTokens));
    expect(FtsQuery.parse('dörr Dörr DÖRR').tokens, hasLength(1));
    expect(FtsQuery.parse('x' * 100000).tokens, hasLength(1));
  });
}
