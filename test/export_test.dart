import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/domain/export.dart';
import 'package:fuel_log/domain/fleet.dart';

import 'fixtures.dart';

void main() {
  test('dates', () {
    final d = DateTime(2026, 12, 8, 7, 5);
    expect(formatDate(d), '8 Dec 2026');
    expect(formatDateTime(d), '8 Dec 2026, 07:05');
    expect(isoMinute(d), '2026-12-08 07:05');
  });

  test('csv fields are quoted and defused', () {
    expect(csvField('plain'), 'plain');
    expect(csvField('a,b'), '"a,b"');
    expect(csvField('say "hi"'), '"say ""hi"""');
    expect(csvField('=SUM(A1)'), "'=SUM(A1)");
    expect(csvField('-12.5'), '-12.5');
    expect(csvField('@cmd'), "'@cmd");
  });

  test('fills CSV has one row per fill with exact figures', () {
    final lines = fillsCsv(workedBook()).trimRight().split('\r\n');
    expect(lines.length, 9);
    expect(lines.first, startsWith('vehicle,registration,date,odometer_km'));
    expect(lines.first, contains('amount_INR'));
    expect(
      lines[6],
      'Tata 1109,KA-01-AB-1234,2026-11-16 08:00,12200,220,40.000,3600.00,'
      '90.00,no,Suresh,,yes,,',
    );
    expect(lines[8], contains('WATCH: ₹105/L is 17% above'));
  });

  test('tanks CSV has one row per measured tank', () {
    final lines = tanksCsv(workedBook()).trimRight().split('\r\n');
    expect(lines.length, 7);
    expect(
      lines[5],
      startsWith(
        'Tata 1109,KA-01-AB-1234,2026-11-13 08:00,2026-11-18 08:00,420,'
        '120.000,10800.00,3.50,25.71,,5.00,last 4 tanks,30.0,36.000,"ALERT:',
      ),
    );
  });

  test('an empty book exports just the headers', () {
    expect(fillsCsv(FleetBook.empty).trimRight().split('\r\n').length, 1);
    expect(tanksCsv(FleetBook.empty).trimRight().split('\r\n').length, 1);
  });
}
