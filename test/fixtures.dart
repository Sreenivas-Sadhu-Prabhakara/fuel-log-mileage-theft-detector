import 'package:fuel_log/domain/fleet.dart';

/// The worked example used in the README and on the explainer site: a
/// 160-litre truck doing about 5 km/L on ₹90 diesel, with one tank that
/// comes in short and one receipt that is overpriced.
const truck = Vehicle(
  id: 'v1',
  name: 'Tata 1109',
  registration: 'KA-01-AB-1234',
  tankMl: 160000,
);

Fill fill(
  String id,
  int day,
  int odo,
  int litres,
  int rupees, {
  bool full = true,
  String driver = 'Ravi',
  String? photo = 'p.jpg',
  String vehicleId = 'v1',
}) => Fill(
  id: id,
  vehicleId: vehicleId,
  at: DateTime(2026, 11, day, 8),
  odometerKm: odo,
  litresMl: litres * 1000,
  amountMinor: rupees * 100,
  full: full,
  driver: driver,
  photoPath: photo,
);

List<Fill> workedExample() => [
  fill('f1', 1, 10000, 100, 9000), // starting line
  fill('f2', 4, 10500, 100, 9000), // 5.0 km/L
  fill('f3', 7, 11000, 100, 9000), // 5.0
  fill('f4', 10, 11480, 100, 9000), // 4.8
  fill('f5', 13, 11980, 100, 9000), // 5.0
  fill('f6', 16, 12200, 40, 3600, full: false, driver: 'Suresh'),
  fill('f7', 18, 12400, 80, 7200, driver: 'Suresh'), // 420 km / 120 L = 3.5
  fill('f8', 21, 12900, 100, 10500), // 5.0 km/L but ₹105/L
];

FleetBook workedBook() =>
    FleetBook(vehicles: const [truck], fills: workedExample());
