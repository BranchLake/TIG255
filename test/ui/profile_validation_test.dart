import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/format.dart';
import 'package:shelter/ui/guide/guide_page.dart';
import 'package:shelter/ui/setup/profile_validation.dart';

void main() {
  group('validatePlaces', () {
    test('empty is allowed', () {
      expect(validatePlaces(''), isNull);
      expect(validatePlaces(null), isNull);
      expect(validatePlaces('  '), isNull);
    });
    test('positive integers are allowed', () {
      expect(validatePlaces('1'), isNull);
      expect(validatePlaces('60'), isNull);
    });
    test('zero, negatives and non-numbers are rejected', () {
      for (final bad in ['0', '-5', '2,5', 'abc']) {
        expect(validatePlaces(bad), isNotNull, reason: bad);
      }
    });
  });

  group('validateConstructionYear', () {
    test('empty is allowed', () {
      expect(validateConstructionYear('', currentYear: 2026), isNull);
    });
    test('1938 up to the current year is allowed', () {
      expect(validateConstructionYear('1938', currentYear: 2026), isNull);
      expect(validateConstructionYear('1972', currentYear: 2026), isNull);
      expect(validateConstructionYear('2026', currentYear: 2026), isNull);
    });
    test('outside the range or not four digits is rejected', () {
      for (final bad in ['1937', '2027', '972', '19720', 'abcd']) {
        expect(validateConstructionYear(bad, currentYear: 2026), isNotNull,
            reason: bad);
      }
      expect(validateConstructionYear('2027', currentYear: 2026),
          'Ange byggåret med fyra siffror, mellan 1938 och 2026.');
    });
  });

  test('Swedish number formatting', () {
    expect(formatGb(2.58), '2,6\u00A0GB');
    expect(formatGb(1.5), '1,5\u00A0GB');
    expect(formatPercent(45), '45\u00A0%');
  });

  test('Guide profile line', () {
    expect(
        GuidePage.profileLine(const ShelterProfile(
            name: 'Källaren, Storgatan 4', constructionYear: 1972)),
        'Källaren, Storgatan 4 · Byggår 1972');
    expect(GuidePage.profileLine(const ShelterProfile(name: '  ')),
        'Byggår okänt');
    expect(GuidePage.profileLine(const ShelterProfile(name: 'Källaren')),
        'Källaren · Byggår okänt');
  });
}
