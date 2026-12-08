/// The fuel log itself: vehicles, the fills logged against them, and the
/// owner's detection thresholds. Immutable; every change returns a new book.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'units.dart';

/// One vehicle in the fleet.
class Vehicle {
  const Vehicle({
    required this.id,
    required this.name,
    this.registration = '',
    this.tankMl,
    this.expectedKmplCenti,
  });

  final String id;

  /// What the owner calls it: "Tata 1109", "Bolero pickup", "Jeep 2".
  final String name;

  /// Number plate, shown on lists and exports.
  final String registration;

  /// Tank capacity in millilitres, if known. A fill bigger than this is
  /// flagged.
  final int? tankMl;

  /// The km/litre the owner expects from this vehicle, in hundredths (4.50
  /// km/l → 450). When set it is the yardstick for every tank; when not, the
  /// vehicle's own recent tanks are.
  final int? expectedKmplCenti;

  double? get expectedKmpl =>
      expectedKmplCenti == null ? null : expectedKmplCenti! / 100;

  String get label => registration.isEmpty ? name : '$name · $registration';

  Vehicle copyWith({
    String? name,
    String? registration,
    int? Function()? tankMl,
    int? Function()? expectedKmplCenti,
  }) => Vehicle(
    id: id,
    name: name ?? this.name,
    registration: registration ?? this.registration,
    tankMl: tankMl == null ? this.tankMl : tankMl(),
    expectedKmplCenti: expectedKmplCenti == null
        ? this.expectedKmplCenti
        : expectedKmplCenti(),
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'registration': registration,
    'tankMl': tankMl,
    'expectedKmplCenti': expectedKmplCenti,
  };

  factory Vehicle.fromJson(Map<String, Object?> j) => Vehicle(
    id: j['id']! as String,
    name: j['name']! as String,
    registration: (j['registration'] as String?) ?? '',
    tankMl: j['tankMl'] as int?,
    expectedKmplCenti: j['expectedKmplCenti'] as int?,
  );
}

/// One visit to the pump.
class Fill {
  const Fill({
    required this.id,
    required this.vehicleId,
    required this.at,
    required this.odometerKm,
    required this.litresMl,
    required this.amountMinor,
    required this.full,
    this.driver = '',
    this.station = '',
    this.photoPath,
    this.note = '',
  });

  final String id;
  final String vehicleId;

  /// When the fill happened (local time, as typed or as stamped).
  final DateTime at;

  /// Odometer reading at the pump, whole km.
  final int odometerKm;

  /// Litres on the pump display, in millilitres.
  final int litresMl;

  /// Amount on the receipt, in minor units.
  final int amountMinor;

  /// True when the tank was filled until the nozzle clicked off. Mileage can
  /// only be measured between two full fills; a part fill is carried into the
  /// next full one.
  final bool full;

  final String driver;
  final String station;

  /// Where the photo of the pump display or receipt is kept on this phone.
  final String? photoPath;

  final String note;

  bool get hasPhoto => photoPath != null && photoPath!.isNotEmpty;

  int get pricePerLitre => pricePerLitreMinor(amountMinor, litresMl);

  Map<String, Object?> toJson() => {
    'id': id,
    'vehicleId': vehicleId,
    'at': at.toIso8601String(),
    'odometerKm': odometerKm,
    'litresMl': litresMl,
    'amountMinor': amountMinor,
    'full': full,
    'driver': driver,
    'station': station,
    'photoPath': photoPath,
    'note': note,
  };

  factory Fill.fromJson(Map<String, Object?> j) => Fill(
    id: j['id']! as String,
    vehicleId: j['vehicleId']! as String,
    at: DateTime.parse(j['at']! as String),
    odometerKm: j['odometerKm']! as int,
    litresMl: j['litresMl']! as int,
    amountMinor: j['amountMinor']! as int,
    full: j['full']! as bool,
    driver: (j['driver'] as String?) ?? '',
    station: (j['station'] as String?) ?? '',
    photoPath: j['photoPath'] as String?,
    note: (j['note'] as String?) ?? '',
  );
}

/// The owner's thresholds. Every one is editable in settings; the defaults
/// are starting points, not industry standards.
class DetectionSettings {
  const DetectionSettings({
    this.dropPercent = 15,
    this.pricePercent = 8,
    this.baselineTanks = 5,
    this.minTankKm = 50,
  });

  /// A tank whose km/litre is this many percent below the yardstick is
  /// flagged to watch; twice this many percent is an alert.
  final int dropPercent;

  /// A receipt whose price per litre differs from the vehicle's recent fills
  /// by more than this many percent is flagged.
  final int pricePercent;

  /// How many recent clean tanks (and fills, for price) make the yardstick.
  final int baselineTanks;

  /// Tanks shorter than this are listed but not judged: over a short run the
  /// nozzle click-off point alone swings km/litre too far.
  final int minTankKm;

  DetectionSettings copyWith({
    int? dropPercent,
    int? pricePercent,
    int? baselineTanks,
    int? minTankKm,
  }) => DetectionSettings(
    dropPercent: dropPercent ?? this.dropPercent,
    pricePercent: pricePercent ?? this.pricePercent,
    baselineTanks: baselineTanks ?? this.baselineTanks,
    minTankKm: minTankKm ?? this.minTankKm,
  );

  Map<String, Object?> toJson() => {
    'dropPercent': dropPercent,
    'pricePercent': pricePercent,
    'baselineTanks': baselineTanks,
    'minTankKm': minTankKm,
  };

  factory DetectionSettings.fromJson(Map<String, Object?>? j) {
    if (j == null) return const DetectionSettings();
    const d = DetectionSettings();
    return DetectionSettings(
      dropPercent: (j['dropPercent'] as int?) ?? d.dropPercent,
      pricePercent: (j['pricePercent'] as int?) ?? d.pricePercent,
      baselineTanks: (j['baselineTanks'] as int?) ?? d.baselineTanks,
      minTankKm: (j['minTankKm'] as int?) ?? d.minTankKm,
    );
  }
}

/// The whole log.
class FleetBook {
  const FleetBook({
    this.currency = Currency.inr,
    this.vehicles = const [],
    this.fills = const [],
    this.settings = const DetectionSettings(),
  });

  static const FleetBook empty = FleetBook();

  /// Bumped if the stored shape ever changes incompatibly.
  static const int formatVersion = 1;

  final Currency currency;
  final List<Vehicle> vehicles;
  final List<Fill> fills;
  final DetectionSettings settings;

  Vehicle? vehicleById(String id) {
    for (final v in vehicles) {
      if (v.id == id) return v;
    }
    return null;
  }

  Fill? fillById(String id) {
    for (final f in fills) {
      if (f.id == id) return f;
    }
    return null;
  }

  /// Fills of one vehicle in the order they happened. Ties on time are broken
  /// by odometer, so two receipts typed with the same date stay in road order.
  List<Fill> fillsOf(String vehicleId) {
    final list = fills.where((f) => f.vehicleId == vehicleId).toList();
    list.sort((a, b) {
      final t = a.at.compareTo(b.at);
      return t != 0 ? t : a.odometerKm.compareTo(b.odometerKm);
    });
    return list;
  }

  FleetBook copyWith({
    Currency? currency,
    List<Vehicle>? vehicles,
    List<Fill>? fills,
    DetectionSettings? settings,
  }) => FleetBook(
    currency: currency ?? this.currency,
    vehicles: vehicles ?? this.vehicles,
    fills: fills ?? this.fills,
    settings: settings ?? this.settings,
  );

  /// Adds the vehicle, or replaces the one with the same id.
  FleetBook withVehicle(Vehicle v) {
    final i = vehicles.indexWhere((x) => x.id == v.id);
    final next = [...vehicles];
    if (i < 0) {
      next.add(v);
    } else {
      next[i] = v;
    }
    return copyWith(vehicles: next);
  }

  /// Removes the vehicle and every fill logged against it.
  FleetBook withoutVehicle(String id) => copyWith(
    vehicles: vehicles.where((v) => v.id != id).toList(),
    fills: fills.where((f) => f.vehicleId != id).toList(),
  );

  /// Adds the fill, or replaces the one with the same id.
  FleetBook withFill(Fill f) {
    final i = fills.indexWhere((x) => x.id == f.id);
    final next = [...fills];
    if (i < 0) {
      next.add(f);
    } else {
      next[i] = f;
    }
    return copyWith(fills: next);
  }

  FleetBook withoutFill(String id) =>
      copyWith(fills: fills.where((f) => f.id != id).toList());

  Map<String, Object?> toJson() => {
    'format': formatVersion,
    'currency': currency.code,
    'settings': settings.toJson(),
    'vehicles': vehicles.map((v) => v.toJson()).toList(),
    'fills': fills.map((f) => f.toJson()).toList(),
  };

  /// Throws [FormatException] for anything that is not a log this app wrote.
  factory FleetBook.fromJson(Object? raw) {
    try {
      final j = raw! as Map<String, Object?>;
      if (j['format'] != formatVersion) {
        throw FormatException('unknown format ${j['format']}');
      }
      return FleetBook(
        currency: Currency.fromCode(j['currency'] as String?),
        settings: DetectionSettings.fromJson(
          j['settings'] as Map<String, Object?>?,
        ),
        vehicles: [
          for (final v in j['vehicles']! as List<Object?>)
            Vehicle.fromJson(v! as Map<String, Object?>),
        ],
        fills: [
          for (final f in j['fills']! as List<Object?>)
            Fill.fromJson(f! as Map<String, Object?>),
        ],
      );
    } on FormatException {
      rethrow;
    } on TypeError catch (e) {
      throw FormatException('unexpected shape: $e');
    }
  }
}

/// What the person typed into the fill form, before it becomes a [Fill].
class FillInput {
  const FillInput({
    required this.at,
    required this.odometer,
    required this.litres,
    required this.amount,
    required this.full,
  });

  final DateTime at;
  final String odometer;
  final String litres;
  final String amount;
  final bool full;
}

/// The result of checking a [FillInput] against the vehicle's log.
class FillCheckResult {
  const FillCheckResult({
    this.odometerKm,
    this.litresMl,
    this.amountMinor,
    this.errors = const {},
    this.warnings = const [],
  });

  final int? odometerKm;
  final int? litresMl;
  final int? amountMinor;

  /// Field name → why it cannot be saved.
  final Map<String, String> errors;

  /// Shown before saving but not blocking: these are exactly the oddities the
  /// log exists to record, so refusing them would hide them.
  final List<String> warnings;

  bool get ok => errors.isEmpty;
}

/// Parses and checks one fill before it is saved.
///
/// [neighbours] are the vehicle's other fills; [vehicle] supplies the tank
/// size. A wrong-way odometer or an over-size fill is a *warning*, not an
/// error — it is saved and flagged, because a log that refuses a suspicious
/// receipt is a log that cannot show it.
FillCheckResult checkFillInput(
  FillInput input, {
  required Vehicle vehicle,
  required List<Fill> neighbours,
  required DateTime now,
}) {
  final errors = <String, String>{};
  final warnings = <String>[];

  final odo = parseOdometer(input.odometer);
  if (input.odometer.trim().isEmpty) {
    errors['odometer'] = 'Enter the odometer reading.';
  } else if (odo == null) {
    errors['odometer'] = 'Whole kilometres only, e.g. 45230.';
  }

  final ml = parseLitres(input.litres);
  if (input.litres.trim().isEmpty) {
    errors['litres'] = 'Enter the litres on the pump.';
  } else if (ml == null || ml == 0) {
    errors['litres'] = 'Litres up to 3 decimals, more than 0, at most 2000.';
  }

  final amount = parseMoney(input.amount);
  if (input.amount.trim().isEmpty) {
    errors['amount'] = 'Enter the amount on the receipt.';
  } else if (amount == null || amount == 0) {
    errors['amount'] = 'An amount up to 2 decimals, more than 0.';
  }

  if (input.at.isAfter(now.add(const Duration(minutes: 5)))) {
    errors['at'] = 'The date is in the future.';
  }

  if (odo != null) {
    Fill? before;
    Fill? after;
    for (final f in neighbours) {
      if (!f.at.isAfter(input.at)) {
        if (before == null || !f.at.isBefore(before.at)) before = f;
      } else if (after == null || f.at.isBefore(after.at)) {
        after = f;
      }
    }
    if (before != null && odo < before.odometerKm) {
      warnings.add(
        'Odometer is lower than the previous fill '
        '(${formatKm(before.odometerKm)} km). It will be flagged.',
      );
    } else if (before != null && odo == before.odometerKm) {
      warnings.add(
        'Same odometer as the previous fill. It will be flagged unless '
        'this is a second receipt at the same stop.',
      );
    }
    if (after != null && odo > after.odometerKm) {
      warnings.add(
        'Odometer is higher than the next fill '
        '(${formatKm(after.odometerKm)} km). Check the date.',
      );
    }
  }
  final tank = vehicle.tankMl;
  if (ml != null && tank != null && ml > tank) {
    warnings.add(
      'More than the ${formatLitres(tank)} L tank holds. It will be flagged.',
    );
  }

  return FillCheckResult(
    odometerKm: odo,
    litresMl: ml,
    amountMinor: amount,
    errors: errors,
    warnings: warnings,
  );
}
