import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/features/finance/domain/money.dart';

void main() {
  group('parseMinor', () {
    test('whole-unit currency (TZS)', () {
      expect(parseMinor('2500', 'TZS'), 2500);
      expect(parseMinor('2,500', 'TZS'), 2500);
      expect(parseMinor(' 1 000 000 ', 'TZS'), 1000000);
      expect(parseMinor('2500.5', 'TZS'), isNull);
    });

    test('two-decimal currency (USD)', () {
      expect(parseMinor('12.50', 'USD'), 1250);
      expect(parseMinor('12.5', 'USD'), 1250);
      expect(parseMinor('12', 'USD'), 1200);
      expect(parseMinor('0.1', 'USD'), 10);
      expect(parseMinor('12.505', 'USD'), isNull);
    });

    test('rejects invalid input', () {
      for (final bad in ['', 'abc', '-5', '1.2.3', '12,5,0,0.', '99999999999999']) {
        expect(parseMinor(bad, 'USD'), isNull, reason: bad);
      }
    });

    test('is exact where doubles are not', () {
      // 0.1 + 0.2 != 0.3 with doubles; in minor units it is exactly 30.
      expect(parseMinor('0.1', 'USD')! + parseMinor('0.2', 'USD')!, 30);
    });
  });

  group('formatMinor', () {
    test('formats with grouping and symbol', () {
      expect(formatMinor(2500, 'TZS'), 'TSh 2,500');
      expect(formatMinor(-2500, 'TZS'), '-TSh 2,500');
      expect(formatMinor(123456, 'USD'), r'$1,234.56');
      expect(formatMinor(5, 'USD'), r'$0.05');
      expect(formatMinor(0, 'TZS'), 'TSh 0');
    });

    test('round-trips through minorToPlain and parseMinor', () {
      for (final minor in [0, 5, 100, 123456, 99999999]) {
        expect(parseMinor(minorToPlain(minor, 'USD'), 'USD'), minor);
        expect(parseMinor(minorToPlain(minor, 'TZS'), 'TZS'), minor);
      }
    });
  });
}
