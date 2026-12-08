import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/data/fleet_repository.dart';
import 'package:fuel_log/data/fleet_store.dart';
import 'package:fuel_log/domain/fleet.dart';

import 'fixtures.dart';

void main() {
  late Directory dir;
  setUp(() {
    final base = Directory('.tmp')..createSync(recursive: true);
    dir = base.createTempSync('store_test_');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  File logFile() => File('${dir.path}/${FleetRepository.fileName}');
  DateTime clock() => DateTime(2026, 11, 30, 12);

  FillInput input(String odo, String litres, String amount, {int day = 25}) =>
      FillInput(
        at: DateTime(2026, 11, day, 9),
        odometer: odo,
        litres: litres,
        amount: amount,
        full: true,
      );

  test('a saved log is there after a restart', () async {
    final store = FleetStore(FleetRepository(logFile()), clock: clock);
    final v = await store.addVehicle(name: 'Bolero', registration: 'ka01x');
    expect(v.registration, 'KA01X');
    await store.saveFill(vehicleId: v.id, input: input('1000', '40', '3600'));
    await store.saveFill(
      vehicleId: v.id,
      input: input('1500', '40.5', '3,645', day: 26),
      driver: ' Anil ',
    );

    final again = FleetStore(FleetRepository(logFile()), clock: clock);
    expect(again.loadWarning, isNull);
    expect(again.book.fills.length, 2);
    final r = again.reportFor(v.id)!;
    expect(r.tanks.single.km, 500);
    expect(r.tanks.single.litresMl, 40500);
    expect(again.lastDriver(v.id), 'Anil');
  });

  test('the store refuses a fill the rules refuse', () async {
    final store = FleetStore(FleetRepository.memory(), clock: clock);
    final v = await store.addVehicle(name: 'Jeep');
    expect(
      await store.saveFill(vehicleId: v.id, input: input('', '10', '900')),
      isNull,
    );
    expect(
      await store.saveFill(vehicleId: 'nope', input: input('1', '10', '900')),
      isNull,
    );
    expect(store.book.fills, isEmpty);
    expect(store.saveError, isNull, reason: 'memory mode is not an error');
  });

  test('editing a fill replaces it and is checked without itself', () async {
    final store = FleetStore(FleetRepository.memory(), clock: clock);
    final v = await store.addVehicle(name: 'Jeep');
    final f = await store.saveFill(
      vehicleId: v.id,
      input: input('1000', '10', '900'),
    );
    final edited = await store.saveFill(
      vehicleId: v.id,
      input: input('1001', '10', '900'),
      replacingId: f!.id,
    );
    expect(edited!.id, f.id);
    expect(store.book.fills.single.odometerKm, 1001);
  });

  test('deleting a vehicle hands back its photo paths', () async {
    final store = FleetStore(FleetRepository.memory(), clock: clock);
    final v = await store.addVehicle(name: 'Jeep');
    await store.saveFill(
      vehicleId: v.id,
      input: input('1000', '10', '900'),
      photoPath: '/x/a.jpg',
    );
    expect(await store.deleteVehicle(v.id), ['/x/a.jpg']);
    expect(store.book.fills, isEmpty);
  });

  test('an unreadable file is set aside, never overwritten', () async {
    logFile().writeAsStringSync('{not json');
    final store = FleetStore(FleetRepository(logFile()), clock: clock);
    expect(store.book.vehicles, isEmpty);
    expect(store.loadWarning, contains('kept aside'));
    final aside = dir.listSync().whereType<File>().where(
      (f) => f.path.contains('.unreadable-'),
    );
    expect(aside.single.readAsStringSync(), '{not json');
  });

  test('the file on disk is the documented JSON shape', () async {
    final repo = FleetRepository(logFile());
    expect(await repo.save(workedBook()), isTrue);
    final j = jsonDecode(logFile().readAsStringSync()) as Map<String, Object?>;
    expect(j['format'], 1);
    expect((j['fills']! as List).length, 8);
    expect(File('${logFile().path}.tmp').existsSync(), isFalse);
  });
}
