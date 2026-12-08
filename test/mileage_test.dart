import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/domain/fleet.dart';
import 'package:fuel_log/domain/mileage.dart';
import 'package:fuel_log/domain/units.dart';

import 'fixtures.dart';

VehicleReport review(
  List<Fill> fills, {
  Vehicle vehicle = truck,
  DetectionSettings settings = const DetectionSettings(),
}) => reviewVehicle(vehicle, fills, settings, Currency.inr);

List<FlagKind> kinds(Iterable<Flag> flags) => [for (final f in flags) f.kind];

void main() {
  group('full-to-full tanks', () {
    test('the worked example measures six tanks', () {
      final r = review(workedExample());
      expect(r.tanks.length, 6);
      expect([for (final t in r.tanks) t.km], [500, 500, 480, 500, 420, 500]);
      expect([for (final t in r.tanks) t.kmpl], [5.0, 5.0, 4.8, 5.0, 3.5, 5.0]);
      expect(r.tanks.first.costPerKmMinor, 1800); // ₹9,000 / 500 km = ₹18
    });

    test('the first full fill only sets the starting line', () {
      final r = review(workedExample());
      expect(r.tanks.first.start.id, 'f1');
      expect(r.tanks.first.litresMl, 100000);
      // 720 L bought in all; f1's 100 L is not in any tank.
      expect(r.litresMl, 620000);
      expect(r.km, 2900);
      expect(r.costMinor, 5730000);
      expect(r.spendMinor, 6630000, reason: 'spend counts every receipt');
    });

    test('a part fill is carried into the next full fill', () {
      final t = review(workedExample()).tanks[4];
      expect([for (final f in t.fills) f.id], ['f6', 'f7']);
      expect(t.litresMl, 120000);
      expect(t.costMinor, 1080000);
      expect(t.driver, '', reason: 'Ravi started it, Suresh filled it');
    });

    test('fuel after the last full fill is open, not lost', () {
      final fills = [
        ...workedExample(),
        fill('f9', 23, 13100, 30, 2700, full: false),
      ];
      final r = review(fills);
      expect(r.tanks.length, 6);
      expect(r.openLitresMl, 30000);
    });

    test('part fills before the first full fill are uncounted', () {
      final r = review([
        fill('a', 1, 100, 20, 1800, full: false),
        fill('b', 2, 300, 50, 4500),
        fill('c', 3, 800, 100, 9000),
      ]);
      expect(r.uncountedLitresMl, 20000);
      expect(r.tanks.single.km, 500);
      expect(r.tanks.single.litresMl, 100000);
    });

    test('no full fill yet: nothing measured, no crash', () {
      final r = review([fill('a', 1, 100, 20, 1800, full: false)]);
      expect(r.tanks, isEmpty);
      expect(r.kmpl, isNull);
      expect(r.costPerKmMinor, isNull);
    });
  });

  group('mileage drop', () {
    test('the short tank is an alert, with the fuel it is short', () {
      final t = review(workedExample()).tanks[4];
      expect(t.yardstickKmpl, 5.0);
      expect(t.yardstickSource, 'last 4 tanks');
      expect(t.dropPercent, closeTo(30, 1e-9));
      expect(t.flags.single.kind, FlagKind.mileageDrop);
      expect(t.flags.single.severity, Severity.alert); // 30% ≥ 2 × 15%
      // 420 km at 5 km/L needs 84 L; 120 L went in.
      expect(t.excessMl, 36000);
      expect(t.excessCostMinor, 324000);
      expect(t.flags.single.message, contains('36 L'));
      expect(t.flags.single.message, contains('₹3,240'));
    });

    test('ordinary variation is not flagged', () {
      final r = review(workedExample());
      final flagged = [
        for (final t in r.tanks)
          if (t.dropFlagged) t.end.id,
      ];
      expect(flagged, ['f7']);
    });

    test('no judgement until three clean tanks exist', () {
      final r = review(workedExample());
      expect(r.tanks[0].yardstickKmpl, isNull);
      expect(r.tanks[2].yardstickKmpl, isNull);
      expect(r.tanks[3].yardstickKmpl, 5.0);
    });

    test('a flagged tank never becomes part of the yardstick', () {
      // Two bad tanks in a row: the second is still judged against 5.0.
      final fills = [
        ...workedExample().take(5),
        fill('x1', 15, 12330, 100, 9000), // 350 km / 100 L = 3.5
        fill('x2', 17, 12680, 100, 9000), // 3.5 again
      ];
      final tanks = review(fills).tanks;
      expect(tanks[4].dropFlagged, isTrue);
      expect(tanks[5].yardstickKmpl, 5.0);
      expect(tanks[5].dropFlagged, isTrue);
    });

    test('between one and two thresholds is a watch', () {
      final fills = [
        ...workedExample().take(5),
        fill('w', 15, 12380, 100, 9000), // 4.0 km/L = 20% down
      ];
      final flag = review(fills).tanks.last.flags.single;
      expect(flag.severity, Severity.watch);
    });

    test('the owner\'s expected figure judges from the first tank', () {
      final v = truck.copyWith(expectedKmplCenti: () => 600);
      final r = review(workedExample(), vehicle: v);
      expect(r.tanks.first.yardstickSource, 'your figure');
      expect(r.tanks.first.dropPercent, closeTo(16.67, 0.01));
      expect(r.tanks.first.flags.single.severity, Severity.watch);
    });

    test('short tanks are measured but not judged', () {
      final fills = [
        ...workedExample().take(5),
        fill('s', 14, 12020, 20, 1800), // 40 km / 20 L = 2.0, but only 40 km
      ];
      final t = review(fills).tanks.last;
      expect(t.kmpl, 2.0);
      expect(t.flags, isEmpty);
    });

    test('thresholds come from settings', () {
      final r = review(
        workedExample(),
        settings: const DetectionSettings(dropPercent: 40),
      );
      expect(r.tanks.any((t) => t.dropFlagged), isFalse);
    });
  });

  group('fill-level flags', () {
    test('overpriced receipt is flagged against recent prices', () {
      final r = review(workedExample());
      final last = r.reviews.last;
      expect(kinds(last.flags), [FlagKind.priceOutOfLine]);
      expect(last.flags.single.message, contains('17% above'));
      expect(last.flags.single.message, contains('₹90/L'));
      final others = r.reviews.take(7).expand((x) => x.flags);
      expect(kinds(others), isNot(contains(FlagKind.priceOutOfLine)));
    });

    test(
      'odometer going backwards is an alert and its tank is not measured',
      () {
        final r = review([
          fill('a', 1, 10000, 100, 9000),
          fill('b', 2, 10500, 100, 9000),
          fill('c', 3, 10400, 100, 9000),
          fill('d', 4, 10900, 100, 9000),
        ]);
        expect(kinds(r.reviews[2].flags), [FlagKind.odometerBackwards]);
        expect(r.reviews[2].worst, Severity.alert);
        expect(r.reviews[2].kmSincePrevious, -100);
        // a→b measured; b→c has no distance; c→d is fine again.
        expect([for (final t in r.tanks) t.km], [500, 500]);
        expect(r.uncountedLitresMl, 100000);
      },
    );

    test('a part fill out of odometer order spoils only its own tank', () {
      final r = review([
        fill('a', 1, 10000, 100, 9000),
        fill('b', 2, 9990, 30, 2700, full: false),
        fill('c', 3, 10500, 70, 6300),
      ]);
      expect(r.tanks, isEmpty);
      expect(r.uncountedLitresMl, 100000);
    });

    test('same odometer twice is a watch', () {
      final r = review([
        fill('a', 1, 10000, 100, 9000),
        fill('b', 1, 10000, 5, 450),
      ]);
      expect(kinds(r.reviews[1].flags), [FlagKind.odometerStuck]);
    });

    test('more than the tank holds is an alert', () {
      final r = review([fill('a', 1, 10000, 175, 15750)]);
      expect(kinds(r.reviews.single.flags), [FlagKind.overTankCapacity]);
    });

    test('a missing photo is information only', () {
      final r = review([fill('a', 1, 10000, 100, 9000, photo: null)]);
      expect(r.reviews.single.flags.single.severity, Severity.info);
      expect(r.countAt(Severity.alert), 0);
    });
  });

  group('drivers and fleet', () {
    test('tanks are credited to the one driver named on all their fills', () {
      final d = review(workedExample()).drivers;
      expect(d.length, 1);
      expect(d.single.driver, 'Ravi');
      expect(d.single.tanks, 4); // the two tanks Suresh touched are left out
      expect(d.single.kmpl, closeTo(1980 / 400, 1e-9));
    });

    test('worst driver first', () {
      final fills = [
        fill('a', 1, 10000, 100, 9000, driver: 'A'),
        fill('b', 2, 10500, 100, 9000, driver: 'A'),
        fill('c', 3, 10900, 100, 9000, driver: 'B'),
        fill('d', 4, 11200, 100, 9000, driver: 'B'),
      ];
      final d = review(fills).drivers;
      // b→c spans A and B, so it is credited to nobody.
      expect([for (final x in d) x.driver], ['B', 'A']);
      expect(d.first.kmpl, 3.0);
    });

    test('reviewFleet covers every vehicle with only its own fills', () {
      final other = const Vehicle(id: 'v2', name: 'Bolero');
      final book = workedBook()
          .withVehicle(other)
          .withFill(fill('o1', 1, 500, 40, 3600, vehicleId: 'v2'))
          .withFill(fill('o2', 3, 1000, 40, 3600, vehicleId: 'v2'));
      final reports = reviewFleet(book);
      expect(reports.length, 2);
      expect(reports[1].tanks.single.kmpl, 12.5);
      expect(reports[0].tanks.length, 6);
    });

    test('median', () {
      expect(median([3, 1, 2]), 2);
      expect(median([4, 1, 3, 2]), 2.5);
    });
  });
}
