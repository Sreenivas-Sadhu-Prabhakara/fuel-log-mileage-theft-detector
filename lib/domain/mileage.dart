/// Mileage per tank, cost per km, and the flags that point at missing fuel.
///
/// The method is the ordinary *full-to-full* (tank-to-tank) one: mileage can
/// only be known between two fills that both filled the tank to the top. The
/// distance is the odometer difference; the fuel burned is every litre put in
/// after the first full fill, up to and including the second — part fills in
/// between included. Fuel in the very first full fill is not counted, because
/// it only brought the tank to the starting line.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'fleet.dart';
import 'units.dart';

enum Severity { info, watch, alert }

enum FlagKind {
  /// Odometer lower than the previous fill: rolled back, swapped, or typed
  /// wrong. Either way the distance cannot be trusted.
  odometerBackwards,

  /// Odometer unchanged since the previous fill.
  odometerStuck,

  /// More litres than the tank can hold — fuel billed that did not go into
  /// this vehicle.
  overTankCapacity,

  /// Price per litre out of line with the vehicle's recent receipts.
  priceOutOfLine,

  /// No photo of the pump display or receipt.
  noPhoto,

  /// km/litre for the tank well below the yardstick.
  mileageDrop,
}

class Flag {
  const Flag(this.kind, this.severity, this.message);
  final FlagKind kind;
  final Severity severity;
  final String message;

  @override
  String toString() => '${severity.name}: $message';
}

/// One fill with what can be said about it on its own.
class FillReview {
  const FillReview({
    required this.fill,
    required this.kmSincePrevious,
    required this.flags,
  });

  final Fill fill;

  /// Odometer difference from the previous fill; null for the first.
  final int? kmSincePrevious;
  final List<Flag> flags;

  Severity? get worst => worstOf(flags);
}

/// The stretch between two full fills — the unit mileage is measured in.
class Tank {
  const Tank({
    required this.start,
    required this.fills,
    required this.km,
    required this.litresMl,
    required this.costMinor,
    required this.driver,
    this.yardstickKmpl,
    this.yardstickSource = '',
    this.flags = const [],
  });

  /// The full fill the stretch starts from. Its own litres are not counted.
  final Fill start;

  /// Every fill after [start], up to and including the closing full fill.
  final List<Fill> fills;

  Fill get end => fills.last;

  final int km;
  final int litresMl;
  final int costMinor;

  /// The one driver named on every fill of the stretch, or '' when the
  /// fills name nobody or more than one person.
  final String driver;

  /// The km/litre this tank is judged against, or null if there is none yet.
  final double? yardstickKmpl;

  /// 'your figure' or 'last N tanks'.
  final String yardstickSource;

  final List<Flag> flags;

  double get kmpl => km * 1000 / litresMl;

  /// Cost of one km in minor units, rounded.
  int get costPerKmMinor => roundDiv(costMinor, km);

  /// How far below the yardstick, in percent. Negative when better.
  double? get dropPercent => yardstickKmpl == null
      ? null
      : (yardstickKmpl! - kmpl) / yardstickKmpl! * 100;

  /// Litres beyond what the distance needs at the yardstick, or 0.
  int get excessMl {
    final y = yardstickKmpl;
    if (y == null) return 0;
    final needed = (km * 1000 / y).round();
    return litresMl > needed ? litresMl - needed : 0;
  }

  /// What [excessMl] cost at this tank's own average price.
  int get excessCostMinor => roundDiv(excessMl * costMinor, litresMl);

  bool get dropFlagged => flags.any((f) => f.kind == FlagKind.mileageDrop);
}

/// Mileage for one driver across the tanks that name only them.
class DriverStat {
  const DriverStat({
    required this.driver,
    required this.tanks,
    required this.km,
    required this.litresMl,
    required this.flaggedTanks,
  });
  final String driver;
  final int tanks;
  final int km;
  final int litresMl;
  final int flaggedTanks;
  double get kmpl => km * 1000 / litresMl;
}

/// Everything the app shows for one vehicle.
class VehicleReport {
  const VehicleReport({
    required this.vehicle,
    required this.reviews,
    required this.tanks,
    required this.openLitresMl,
    required this.uncountedLitresMl,
    required this.drivers,
  });

  final Vehicle vehicle;

  /// Every fill, oldest first, with its own flags.
  final List<FillReview> reviews;

  /// Every measurable tank, oldest first.
  final List<Tank> tanks;

  /// Fuel put in since the last full fill — counted once the tank is next
  /// filled to the top.
  final int openLitresMl;

  /// Fuel that can never be counted: part fills before the first full fill,
  /// and the fills of a stretch whose odometer went the wrong way.
  final int uncountedLitresMl;

  final List<DriverStat> drivers;

  int get km => tanks.fold(0, (s, t) => s + t.km);
  int get litresMl => tanks.fold(0, (s, t) => s + t.litresMl);
  int get costMinor => tanks.fold(0, (s, t) => s + t.costMinor);
  int get excessMl => tanks.fold(0, (s, t) => s + t.excessMl);
  int get excessCostMinor => tanks.fold(0, (s, t) => s + t.excessCostMinor);

  /// Total spend on every fill logged, measured or not.
  int get spendMinor => reviews.fold(0, (s, r) => s + r.fill.amountMinor);

  double? get kmpl => litresMl == 0 ? null : km * 1000 / litresMl;
  int? get costPerKmMinor => km == 0 ? null : roundDiv(costMinor, km);
  Tank? get lastTank => tanks.isEmpty ? null : tanks.last;

  /// Every flag on every fill and tank.
  Iterable<Flag> get allFlags => [
    for (final r in reviews) ...r.flags,
    for (final t in tanks) ...t.flags,
  ];

  int countAt(Severity s) => allFlags.where((f) => f.severity == s).length;
}

Severity? worstOf(Iterable<Flag> flags) {
  Severity? worst;
  for (final f in flags) {
    if (worst == null || f.severity.index > worst.index) worst = f.severity;
  }
  return worst;
}

/// Middle value of a non-empty list (mean of the two middles when even).
double median(List<double> xs) {
  final s = [...xs]..sort();
  final m = s.length ~/ 2;
  return s.length.isOdd ? s[m] : (s[m - 1] + s[m]) / 2;
}

/// The rolling yardstick needs at least this many clean tanks before it
/// judges anything; until then only an owner-entered figure can.
const int minYardstickTanks = 3;

/// The same, for receipts' price per litre.
const int minPriceHistory = 3;

/// Builds the whole report for [vehicle] from its fills.
VehicleReport reviewVehicle(
  Vehicle vehicle,
  List<Fill> fillsInOrder,
  DetectionSettings settings,
  Currency currency,
) {
  final reviews = _reviewFills(vehicle, fillsInOrder, settings, currency);
  final (tanks, open, uncounted) = _buildTanks(
    vehicle,
    fillsInOrder,
    settings,
    currency,
  );
  return VehicleReport(
    vehicle: vehicle,
    reviews: reviews,
    tanks: tanks,
    openLitresMl: open,
    uncountedLitresMl: uncounted,
    drivers: _driverStats(tanks),
  );
}

List<FillReview> _reviewFills(
  Vehicle vehicle,
  List<Fill> fills,
  DetectionSettings settings,
  Currency currency,
) {
  final out = <FillReview>[];
  final prices = <int>[];
  for (var i = 0; i < fills.length; i++) {
    final f = fills[i];
    final flags = <Flag>[];
    int? km;
    if (i > 0) {
      final prev = fills[i - 1];
      km = f.odometerKm - prev.odometerKm;
      if (km < 0) {
        flags.add(
          Flag(
            FlagKind.odometerBackwards,
            Severity.alert,
            'Odometer ${formatKm(f.odometerKm)} is ${formatKm(-km)} km lower '
            'than the previous fill — rolled back, or typed wrong.',
          ),
        );
      } else if (km == 0) {
        flags.add(
          const Flag(
            FlagKind.odometerStuck,
            Severity.watch,
            'Odometer unchanged since the previous fill — a second receipt '
            'at the same stop, or the odometer was not read.',
          ),
        );
      }
    }

    final tank = vehicle.tankMl;
    if (tank != null && f.litresMl > tank) {
      flags.add(
        Flag(
          FlagKind.overTankCapacity,
          Severity.alert,
          '${formatLitres(f.litresMl)} L billed, but the tank holds '
          '${formatLitres(tank)} L.',
        ),
      );
    }

    final price = f.pricePerLitre;
    final history = prices.length > settings.baselineTanks
        ? prices.sublist(prices.length - settings.baselineTanks)
        : prices;
    if (history.length >= minPriceHistory) {
      final usual = median([for (final p in history) p.toDouble()]);
      final diff = (price - usual) / usual * 100;
      if (diff.abs() > settings.pricePercent) {
        final dir = diff > 0 ? 'above' : 'below';
        flags.add(
          Flag(
            FlagKind.priceOutOfLine,
            Severity.watch,
            '${formatMoney(price, currency)}/L is ${diff.abs().round()}% '
            '$dir the usual ${formatMoney(usual.round(), currency)}/L — '
            'check the receipt against the pump.',
          ),
        );
      }
    }
    prices.add(price);

    if (!f.hasPhoto) {
      flags.add(
        const Flag(
          FlagKind.noPhoto,
          Severity.info,
          'No photo of the pump or receipt.',
        ),
      );
    }
    out.add(FillReview(fill: f, kmSincePrevious: km, flags: flags));
  }
  return out;
}

(List<Tank>, int, int) _buildTanks(
  Vehicle vehicle,
  List<Fill> fills,
  DetectionSettings settings,
  Currency currency,
) {
  final tanks = <Tank>[];
  var uncounted = 0;
  Fill? start;
  var pending = <Fill>[];

  for (final f in fills) {
    if (start == null) {
      // Before the first full fill nothing can be measured.
      if (f.full) {
        start = f;
      } else {
        uncounted += f.litresMl;
      }
      continue;
    }
    pending.add(f);
    if (!f.full) continue;

    final stretch = pending;
    pending = <Fill>[];
    final from = start;
    start = f;

    final km = f.odometerKm - from.odometerKm;
    final ml = stretch.fold(0, (s, x) => s + x.litresMl);
    final wrongWay = stretch.any(
      (x) => x.odometerKm < from.odometerKm || x.odometerKm > f.odometerKm,
    );
    if (km <= 0 || wrongWay) {
      // The fill-level flag already says why; the fuel cannot be placed.
      uncounted += ml;
      continue;
    }

    final names = {
      for (final x in [from, ...stretch]) x.driver.trim(),
    };
    final tank = Tank(
      start: from,
      fills: stretch,
      km: km,
      litresMl: ml,
      costMinor: stretch.fold(0, (s, x) => s + x.amountMinor),
      driver: names.length == 1 ? names.first : '',
    );
    tanks.add(_judge(tank, vehicle, tanks, settings, currency));
  }

  final open = pending.fold(0, (s, x) => s + x.litresMl);
  return (tanks, open, uncounted);
}

/// Sets the yardstick on [tank] and flags it if mileage dropped.
///
/// The yardstick is the owner's own expected km/litre if they gave one;
/// otherwise the median of the vehicle's last few tanks that were *not*
/// themselves flagged — so a run of siphoned tanks cannot drag the yardstick
/// down to meet them.
Tank _judge(
  Tank tank,
  Vehicle vehicle,
  List<Tank> earlier,
  DetectionSettings settings,
  Currency currency,
) {
  double? yardstick = vehicle.expectedKmpl;
  var source = 'your figure';
  if (yardstick == null) {
    final clean = earlier
        .where((t) => !t.dropFlagged && t.km >= settings.minTankKm)
        .toList();
    final recent = clean.length > settings.baselineTanks
        ? clean.sublist(clean.length - settings.baselineTanks)
        : clean;
    if (recent.length >= minYardstickTanks) {
      yardstick = median([for (final t in recent) t.kmpl]);
      source = 'last ${recent.length} tanks';
    } else {
      source = '';
    }
  }

  final judged = Tank(
    start: tank.start,
    fills: tank.fills,
    km: tank.km,
    litresMl: tank.litresMl,
    costMinor: tank.costMinor,
    driver: tank.driver,
    yardstickKmpl: yardstick,
    yardstickSource: source,
  );
  final drop = judged.dropPercent;
  if (drop == null || tank.km < settings.minTankKm) return judged;
  if (drop < settings.dropPercent) return judged;

  final severity = drop >= 2 * settings.dropPercent
      ? Severity.alert
      : Severity.watch;
  final flag = Flag(
    FlagKind.mileageDrop,
    severity,
    '${formatKmpl(judged.kmpl)} km/L against ${formatKmpl(yardstick!)} '
    '($source): ${drop.round()}% down. About '
    '${formatLitres(judged.excessMl)} L '
    '(${formatMoney(judged.excessCostMinor, currency)}) more than the '
    'distance needs.',
  );
  return Tank(
    start: judged.start,
    fills: judged.fills,
    km: judged.km,
    litresMl: judged.litresMl,
    costMinor: judged.costMinor,
    driver: judged.driver,
    yardstickKmpl: yardstick,
    yardstickSource: source,
    flags: [flag],
  );
}

List<DriverStat> _driverStats(List<Tank> tanks) {
  final byName = <String, List<Tank>>{};
  for (final t in tanks) {
    if (t.driver.isEmpty) continue;
    byName.putIfAbsent(t.driver, () => []).add(t);
  }
  final out = [
    for (final e in byName.entries)
      DriverStat(
        driver: e.key,
        tanks: e.value.length,
        km: e.value.fold(0, (s, t) => s + t.km),
        litresMl: e.value.fold(0, (s, t) => s + t.litresMl),
        flaggedTanks: e.value.where((t) => t.dropFlagged).length,
      ),
  ];
  out.sort((a, b) => a.kmpl.compareTo(b.kmpl));
  return out;
}

/// Reports for every vehicle in the book, in the book's order.
List<VehicleReport> reviewFleet(FleetBook book) => [
  for (final v in book.vehicles)
    reviewVehicle(v, book.fillsOf(v.id), book.settings, book.currency),
];
