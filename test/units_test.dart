import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/domain/units.dart';

void main() {
  group('parseScaled', () {
    test('money in minor units', () {
      expect(parseMoney('9000'), 900000);
      expect(parseMoney('9,000.5'), 900050);
      expect(parseMoney('₹ 1,234.56'), 123456);
      expect(parseMoney('Rs.500/-'), 50000);
      expect(parseMoney('₱980.25'), 98025);
      expect(parseMoney('12.345'), isNull, reason: 'no silent rounding');
      expect(parseMoney('-5'), isNull);
      expect(parseMoney('abc'), isNull);
      expect(parseMoney(''), isNull);
      expect(parseMoney('1000001'), isNull, reason: 'over the cap');
      expect(parseMoney('99999999999999999999999'), isNull);
    });

    test('litres in millilitres', () {
      expect(parseLitres('45.23'), 45230);
      expect(parseLitres('45.234'), 45234);
      expect(parseLitres('45.2345'), isNull);
      expect(parseLitres('100'), 100000);
      expect(parseLitres('2000'), 2000000);
      expect(parseLitres('2000.001'), isNull);
    });

    test('odometer in whole km', () {
      expect(parseOdometer('45,230'), 45230);
      expect(parseOdometer('45230.4'), isNull);
      expect(parseOdometer('10000000'), isNull);
    });

    test('km per litre in hundredths', () {
      expect(parseKmplCenti('4.5'), 450);
      expect(parseKmplCenti('12'), 1200);
      expect(parseKmplCenti('0'), isNull);
      expect(parseKmplCenti('100'), isNull);
    });
  });

  group('formatting', () {
    test('money groups by currency', () {
      expect(formatMoney(12345678, Currency.inr), '₹1,23,456.78');
      expect(formatMoney(12345600, Currency.php), '₱123,456');
      expect(formatMoney(-1205, Currency.inr), '-₹12.05');
    });

    test('litres and km', () {
      expect(formatLitres(45230), '45.23');
      expect(formatLitres(100000), '100');
      expect(litresToDecimal(45230), '45.230');
      expect(minorToDecimal(900000), '9000.00');
      expect(minorToInput(900050), '9000.5');
      expect(formatKm(1234567), '1,234,567');
      expect(formatKm(-500), '-500');
    });
  });

  test('price per litre is exact integer arithmetic, rounded half-up', () {
    expect(pricePerLitreMinor(900000, 100000), 9000);
    // ₹4,200.00 for 45.23 L = ₹92.858... → ₹92.86
    expect(pricePerLitreMinor(420000, 45230), 9286);
    expect(roundDiv(5, 2), 3);
    expect(roundDiv(4, 3), 1);
  });

  test('a year of receipts adds up to the paisa', () {
    var total = 0;
    for (var i = 0; i < 365; i++) {
      total += parseMoney('4,123.07')!;
    }
    expect(total, 150492055);
    expect(formatMoney(total, Currency.inr), '₹15,04,920.55');
  });
}
