import 'package:flutter/foundation.dart';

import '../domain/fleet.dart';
import '../domain/mileage.dart';
import '../domain/units.dart';
import 'fleet_repository.dart';

/// Holds the one log the app is showing and writes every change straight to
/// the phone. All the arithmetic lives in `lib/domain`; this class only
/// decides *when* to save and where new ids come from.
class FleetStore extends ChangeNotifier {
  FleetStore(this._repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    final loaded = _repository.load();
    _book = loaded.book;
    _loadWarning = loaded.warning;
  }

  final FleetRepository _repository;
  final DateTime Function() _clock;

  late FleetBook _book;
  FleetBook get book => _book;

  DateTime now() => _clock();

  bool get isPersistent => _repository.isPersistent;

  String? _loadWarning;
  String? get loadWarning => _loadWarning;

  /// Set when the last write could not be stored, so the UI can say so
  /// instead of pretending the fill is safe.
  String? _saveError;
  String? get saveError => _saveError;

  int _sequence = 0;
  String _newId(String prefix) {
    _sequence++;
    final stamp = _clock().microsecondsSinceEpoch.toRadixString(36);
    return '$prefix-$stamp-$_sequence';
  }

  List<VehicleReport>? _reports;

  /// Reports for every vehicle, recomputed only when the book changes.
  List<VehicleReport> get reports => _reports ??= reviewFleet(_book);

  VehicleReport? reportFor(String vehicleId) {
    for (final r in reports) {
      if (r.vehicle.id == vehicleId) return r;
    }
    return null;
  }

  Future<void> _commit(FleetBook next) async {
    _book = next;
    _reports = null;
    notifyListeners();
    final ok = await _repository.save(next);
    final error = ok || !_repository.isPersistent
        ? null
        : 'This phone would not store the last change.';
    if (error != _saveError) {
      _saveError = error;
      notifyListeners();
    }
  }

  Future<Vehicle> addVehicle({
    required String name,
    String registration = '',
    int? tankMl,
    int? expectedKmplCenti,
  }) async {
    final v = Vehicle(
      id: _newId('v'),
      name: name.trim(),
      registration: registration.trim().toUpperCase(),
      tankMl: tankMl,
      expectedKmplCenti: expectedKmplCenti,
    );
    await _commit(_book.withVehicle(v));
    return v;
  }

  Future<void> updateVehicle(Vehicle v) async {
    if (_book.vehicleById(v.id) == null) return;
    await _commit(_book.withVehicle(v));
  }

  /// Removes the vehicle and its fills. Returns the photo paths that were
  /// attached, so the caller can delete the files.
  Future<List<String>> deleteVehicle(String id) async {
    final photos = [
      for (final f in _book.fills)
        if (f.vehicleId == id && f.hasPhoto) f.photoPath!,
    ];
    await _commit(_book.withoutVehicle(id));
    return photos;
  }

  /// The only door into the log. Re-checks the input, so a form bug cannot
  /// write a fill the rules would refuse. Returns null if refused.
  Future<Fill?> saveFill({
    required String vehicleId,
    required FillInput input,
    String driver = '',
    String station = '',
    String? photoPath,
    String note = '',
    String? replacingId,
  }) async {
    final vehicle = _book.vehicleById(vehicleId);
    if (vehicle == null) return null;
    final neighbours = _book
        .fillsOf(vehicleId)
        .where((f) => f.id != replacingId)
        .toList();
    final check = checkFillInput(
      input,
      vehicle: vehicle,
      neighbours: neighbours,
      now: _clock(),
    );
    if (!check.ok) return null;
    final fill = Fill(
      id: replacingId ?? _newId('f'),
      vehicleId: vehicleId,
      at: input.at,
      odometerKm: check.odometerKm!,
      litresMl: check.litresMl!,
      amountMinor: check.amountMinor!,
      full: input.full,
      driver: driver.trim(),
      station: station.trim(),
      photoPath: photoPath,
      note: note.trim(),
    );
    await _commit(_book.withFill(fill));
    return fill;
  }

  Future<void> deleteFill(String id) => _commit(_book.withoutFill(id));

  Future<void> setCurrency(Currency c) => _commit(_book.copyWith(currency: c));

  Future<void> setSettings(DetectionSettings s) =>
      _commit(_book.copyWith(settings: s));

  /// The last driver named on this vehicle, to pre-fill the form.
  String lastDriver(String vehicleId) {
    final fills = _book.fillsOf(vehicleId);
    return fills.isEmpty ? '' : fills.last.driver;
  }

  /// Empties the log on this phone. There is no copy anywhere else, so the
  /// caller must confirm first. Returns the photo paths to delete.
  Future<List<String>> deleteEverything() async {
    final photos = [
      for (final f in _book.fills)
        if (f.hasPhoto) f.photoPath!,
    ];
    await _commit(FleetBook.empty);
    return photos;
  }
}
