import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/domain/fleet.dart';
import 'package:fuel_log/domain/units.dart';

import 'fixtures.dart';

void main() {
  group('FleetBook', () {
    test('survives a JSON round trip unchanged', () {
      final book = workedBook().copyWith(
        currency: Currency.php,
        settings: const DetectionSettings(dropPercent: 20, minTankKm: 80),
      );
      final again = FleetBook.fromJson(jsonDecode(jsonEncode(book.toJson())));
      expect(jsonEncode(again.toJson()), jsonEncode(book.toJson()));
      expect(again.currency, Currency.php);
      expect(again.settings.dropPercent, 20);
      expect(again.vehicles.single.tankMl, 160000);
      expect(again.fills.length, 8);
      expect(again.fills[5].full, isFalse);
    });

    test('refuses anything it did not write', () {
      expect(() => FleetBook.fromJson({'format': 99}), throwsFormatException);
      expect(() => FleetBook.fromJson([1, 2]), throwsFormatException);
      expect(
        () => FleetBook.fromJson({'format': 1, 'vehicles': 'x'}),
        throwsFormatException,
      );
    });

    test('fillsOf sorts by time, then odometer', () {
      final book = FleetBook(
        vehicles: const [truck],
        fills: [
          fill('late', 9, 900, 10, 900),
          fill('b', 2, 300, 10, 900),
          fill('a', 2, 200, 10, 900),
        ],
      );
      expect([for (final f in book.fillsOf('v1')) f.id], ['a', 'b', 'late']);
    });

    test('removing a vehicle removes its fills', () {
      final book = workedBook()
          .withVehicle(const Vehicle(id: 'v2', name: 'Jeep'))
          .withFill(fill('j', 1, 10, 10, 900, vehicleId: 'v2'))
          .withoutVehicle('v1');
      expect(book.vehicles.single.id, 'v2');
      expect(book.fills.single.id, 'j');
    });

    test('withVehicle and withFill replace by id', () {
      final book = workedBook()
          .withVehicle(truck.copyWith(name: 'Renamed'))
          .withFill(fill('f1', 1, 10001, 100, 9000));
      expect(book.vehicles.single.name, 'Renamed');
      expect(book.fills.length, 8);
      expect(book.fillById('f1')!.odometerKm, 10001);
      expect(book.withoutFill('f1').fills.length, 7);
    });

    test('copyWith can clear optional vehicle figures', () {
      final v = truck.copyWith(tankMl: () => null);
      expect(v.tankMl, isNull);
      expect(v.label, 'Tata 1109 · KA-01-AB-1234');
    });
  });

  group('checkFillInput', () {
    final now = DateTime(2026, 11, 30);
    FillCheckResult check(
      String odo,
      String litres,
      String amount, {
      DateTime? at,
    }) => checkFillInput(
      FillInput(
        at: at ?? DateTime(2026, 11, 22, 9),
        odometer: odo,
        litres: litres,
        amount: amount,
        full: true,
      ),
      vehicle: truck,
      neighbours: workedExample(),
      now: now,
    );

    test('a clean fill parses with no warnings', () {
      final r = check('13,400', '98.75', '8,887.50');
      expect(r.ok, isTrue);
      expect(r.warnings, isEmpty);
      expect(r.odometerKm, 13400);
      expect(r.litresMl, 98750);
      expect(r.amountMinor, 888750);
    });

    test('missing and malformed fields are errors', () {
      final r = check('', '0', '12.345');
      expect(r.ok, isFalse);
      expect(r.errors.keys, containsAll(['odometer', 'litres', 'amount']));
      expect(check('1.5', '10', '900').errors.keys, ['odometer']);
    });

    test('a future date is refused', () {
      final r = check('13400', '10', '900', at: DateTime(2026, 12, 25));
      expect(r.errors.keys, ['at']);
    });

    test('a backwards odometer is warned, not refused', () {
      final r = check('12800', '10', '900');
      expect(r.ok, isTrue);
      expect(r.warnings.single, contains('lower than the previous fill'));
    });

    test('a back-dated fill is checked against the fill after it', () {
      final r = check('12500', '10', '900', at: DateTime(2026, 11, 17));
      expect(r.warnings.single, contains('higher than the next fill'));
    });

    test('same odometer and over-size fill are warned', () {
      final r = check('12900', '170', '15300');
      expect(r.ok, isTrue);
      expect(r.warnings.length, 2);
      expect(r.warnings.last, contains('160 L tank'));
    });
  });
}
