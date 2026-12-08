import 'package:flutter_test/flutter_test.dart';
import 'package:spray_diary/domain/dates.dart';
import 'package:spray_diary/domain/decimal.dart';

void main() {
  group('dates', () {
    test('valid ISO dates only', () {
      expect(isDate('2026-03-06'), isTrue);
      expect(isDate('2028-02-29'), isTrue);
      expect(isDate('2026-02-29'), isFalse);
      expect(isDate('2026-02-30'), isFalse);
      expect(isDate('2026-13-01'), isFalse);
      expect(isDate('6/3/2026'), isFalse);
      expect(isDate(''), isFalse);
    });

    test('adds days across months, years and leap days', () {
      expect(addDays('2026-03-02', 7), '2026-03-09');
      expect(addDays('2026-01-05', 30), '2026-02-04');
      expect(addDays('2026-12-25', 14), '2027-01-08');
      expect(addDays('2028-02-20', 10), '2028-03-01');
      expect(addDays('2026-03-02', 0), '2026-03-02');
    });

    test('days between is signed', () {
      expect(daysBetween('2026-01-05', '2026-01-20'), 15);
      expect(daysBetween('2026-03-09', '2026-03-06'), -3);
    });

    test('plural', () {
      expect(plural(1, 'day'), '1 day');
      expect(plural(3, 'day'), '3 days');
    });
  });

  group('fixed decimals', () {
    test('parses exactly or refuses', () {
      expect(parseMilli('2'), 2000);
      expect(parseMilli('2.5'), 2500);
      expect(parseMilli('0.125'), 125);
      expect(parseMilli('.5'), 500);
      expect(parseMilli('1,200.5'), 1200500);
      expect(parseMilli('0.1234'), isNull); // never rounded silently
      expect(parseMilli('-1'), isNull);
      expect(parseMilli('abc'), isNull);
      expect(parseMilli(''), isNull);
      expect(parseMilli('.'), isNull);
      expect(parseResidue('0.01'), 100);
      expect(parseResidue('0.0005'), 5);
      expect(parseResidue('0.00005'), isNull);
    });

    test('formats without trailing zeros', () {
      expect(formatMilli(2500), '2.5');
      expect(formatMilli(2000), '2');
      expect(formatMilli(455271), '455.271');
      expect(formatMilli(0), '0');
      expect(formatResidue(80), '0.008');
      expect(formatResidue(-80), '-0.008');
    });

    test('mulDivRound rounds half up and cannot overflow', () {
      expect(mulDivRound(2000, 400000, 1, 1000), 800000);
      expect(mulDivRound(1, 1, 1, 2), 1); // 0.5 → 1
      expect(mulDivRound(1, 1, 1, 3), 0);
      expect(
        mulDivRound(999999999000, 999999999000, 1, 1000000000000),
        999999998000,
      );
    });

    test('acre ↔ hectare ratio is the international acre', () {
      final (n, d) = areaRatio(AreaUnit.acre, AreaUnit.hectare);
      // 2.5 acres = 1.011714 ha (to 6 places).
      expect(mulDivRound(2500000, 1, n, d), 1011714);
      final (n2, d2) = areaRatio(AreaUnit.hectare, AreaUnit.acre);
      // 1 ha = 2.471054 acres.
      expect(mulDivRound(1000000, 1, n2, d2), 2471054);
      expect(areaRatio(AreaUnit.acre, AreaUnit.acre), (1, 1));
    });
  });
}
