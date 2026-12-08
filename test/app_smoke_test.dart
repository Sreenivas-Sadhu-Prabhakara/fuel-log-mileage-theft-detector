import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/data/fleet_repository.dart';
import 'package:fuel_log/data/fleet_store.dart';
import 'package:fuel_log/data/photos.dart';
import 'package:fuel_log/domain/fleet.dart';
import 'package:fuel_log/main.dart';

import 'fixtures.dart';

/// A phone with no camera, so no image needs decoding.
class FakePhotos implements PhotoSource {
  @override
  Future<String?> capture({required bool fromGallery}) async =>
      throw const PhotoUnavailable('No camera in the test.');
  @override
  Future<void> discard(String path) async {}
}

Future<FleetStore> pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(420, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final store = FleetStore(
    FleetRepository.memory(),
    clock: () => DateTime(2026, 11, 30, 12),
  );
  await tester.pumpWidget(FuelLogApp(store: store, photos: FakePhotos()));
  await tester.pumpAndSettle();
  return store;
}

Finder field(String label) => find.widgetWithText(TextField, label);

/// The current page's vertical list (text fields have their own Scrollable).
final page = find.byWidgetPredicate(
  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
);

/// Scrolls the page's list until [f] is built, then taps it.
Future<void> tapVisible(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 300, scrollable: page);
  }
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('add a vehicle, log two fills, see km per litre', (tester) async {
    await pumpApp(tester);
    expect(find.textContaining('Add a vehicle, then log'), findsOneWidget);

    await tester.tap(find.text('Add vehicle'));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Save vehicle'));
    expect(find.text('Give the vehicle a name.'), findsOneWidget);
    await tester.enterText(field('Name *'), 'Bolero');
    await tester.enterText(field('Tank capacity (litres)'), '60');
    await tapVisible(tester, find.text('Save vehicle'));

    expect(
      find.text('Waiting for a second full-tank fill to measure.'),
      findsNothing,
    );
    expect(find.text('No fills yet.'), findsOneWidget);
    await tester.tap(find.text('Bolero'));
    await tester.pumpAndSettle();

    Future<void> logFill(String odo, String litres, String amount) async {
      await tapVisible(tester, find.text('Log a fill'));
      await tester.enterText(field('Odometer (km) *'), odo);
      await tester.enterText(field('Litres on the pump *'), litres);
      await tester.enterText(field('Amount on the receipt (₹) *'), amount);
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Save fill'));
    }

    await logFill('20000', '40', '3600');
    expect(find.textContaining('Log two full fills'), findsOneWidget);
    await logFill('20480', '40', '3600');
    expect(find.text('12.0 km/L'), findsOneWidget);
    expect(find.textContaining('480 km · 40 L'), findsOneWidget);
  });

  testWidgets('the fill form shows price per litre and refuses blanks', (
    tester,
  ) async {
    final store = await pumpApp(tester);
    final v = await store.addVehicle(name: 'Jeep', tankMl: 50000);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jeep'));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Log a fill'));

    await tapVisible(tester, find.text('Save fill'));
    expect(find.text('Enter the odometer reading.'), findsOneWidget);
    expect(store.book.fills, isEmpty);

    await tester.enterText(field('Litres on the pump *'), '55');
    await tester.enterText(field('Amount on the receipt (₹) *'), '5,060');
    await tester.pumpAndSettle();
    expect(find.text('₹92 per litre'), findsOneWidget);
    expect(
      find.textContaining('More than the 50 L tank holds'),
      findsOneWidget,
    );

    await tester.enterText(field('Odometer (km) *'), '700');
    await tapVisible(tester, find.text('Save fill'));
    expect(store.book.fillsOf(v.id).single.litresMl, 55000);
    expect(find.text('Photo of the pump or receipt'), findsNothing);
  });

  testWidgets('the worked example shows the short tank as an alert', (
    tester,
  ) async {
    final store = await pumpApp(tester);
    final v = await store.addVehicle(
      name: 'Tata 1109',
      registration: 'KA-01-AB-1234',
      tankMl: 160000,
    );
    for (final f in workedExample()) {
      await store.saveFill(
        vehicleId: v.id,
        input: FillInput(
          at: f.at,
          odometer: '${f.odometerKm}',
          litres: '${f.litresMl ~/ 1000}',
          amount: '${f.amountMinor ~/ 100}',
          full: f.full,
        ),
        driver: f.driver,
        photoPath: f.photoPath,
      );
    }
    await tester.pumpAndSettle();
    expect(find.text('1 alert'), findsOneWidget);
    expect(find.text('1 to watch'), findsOneWidget);
    expect(find.text('₹3,240'), findsOneWidget);

    await tester.tap(find.text('Tata 1109 · KA-01-AB-1234'));
    await tester.pumpAndSettle();
    expect(find.text('3.5 km/L'), findsOneWidget);
    expect(find.textContaining('30% down'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Ravi'), 300, scrollable: page);
    expect(find.text('Ravi'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.textContaining('17% above'),
      300,
      scrollable: page,
    );
    expect(find.textContaining('17% above'), findsOneWidget);
  });

  testWidgets('settings change thresholds and currency', (tester) async {
    final store = await pumpApp(tester);
    await tester.tap(find.byTooltip('Settings and export'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More Mileage drop to flag'));
    await tester.pumpAndSettle();
    expect(store.book.settings.dropPercent, 16);
    expect(find.text('16%'), findsOneWidget);
    await tester.tap(find.text('₱ PHP'));
    await tester.pumpAndSettle();
    expect(store.book.currency.code, 'PHP');
  });
}
