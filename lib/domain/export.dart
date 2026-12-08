/// Dates as people write them, and the two CSV exports.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'fleet.dart';
import 'mileage.dart';
import 'units.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _two(int n) => n.toString().padLeft(2, '0');

/// `8 Dec 2026`.
String formatDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// `8 Dec 2026, 07:05`.
String formatDateTime(DateTime d) =>
    '${formatDate(d)}, ${_two(d.hour)}:${_two(d.minute)}';

/// `2026-12-08 07:05` — sorts correctly in a spreadsheet.
String isoMinute(DateTime d) =>
    '${d.year}-${_two(d.month)}-${_two(d.day)} ${_two(d.hour)}:${_two(d.minute)}';

/// Quotes a CSV field when it needs it (RFC 4180), and defuses a leading
/// `=`, `+`, `-` or `@` so a spreadsheet does not run it as a formula
/// (plain numbers such as `-5.0` are left alone).
String csvField(String s) {
  var v = s;
  if (v.isNotEmpty && '=+-@'.contains(v[0]) && num.tryParse(v) == null) {
    v = "'$v";
  }
  if (v.contains(RegExp(r'[",\r\n]'))) {
    return '"${v.replaceAll('"', '""')}"';
  }
  return v;
}

String _row(List<String> fields) => fields.map(csvField).join(',');

String _flagText(Iterable<Flag> flags) => flags
    .where((f) => f.severity != Severity.info)
    .map((f) => '${f.severity.name.toUpperCase()}: ${f.message}')
    .join(' | ');

/// Every fill of every vehicle, one row each, with its own flags.
String fillsCsv(FleetBook book) {
  final lines = <String>[
    _row([
      'vehicle', 'registration', 'date', 'odometer_km', 'km_since_previous',
      'litres', 'amount_${book.currency.code}', 'price_per_litre', 'full_tank',
      'driver', 'station', 'photo', 'note', 'flags', //
    ]),
  ];
  for (final report in reviewFleet(book)) {
    final v = report.vehicle;
    for (final r in report.reviews) {
      final f = r.fill;
      lines.add(
        _row([
          v.name,
          v.registration,
          isoMinute(f.at),
          '${f.odometerKm}',
          r.kmSincePrevious == null ? '' : '${r.kmSincePrevious}',
          litresToDecimal(f.litresMl),
          minorToDecimal(f.amountMinor),
          minorToDecimal(f.pricePerLitre),
          f.full ? 'yes' : 'no',
          f.driver,
          f.station,
          f.hasPhoto ? 'yes' : 'no',
          f.note,
          _flagText(r.flags),
        ]),
      );
    }
  }
  return '${lines.join('\r\n')}\r\n';
}

/// Every measured tank of every vehicle: distance, fuel, km/litre, cost/km,
/// the yardstick it was judged against, and its flags.
String tanksCsv(FleetBook book) {
  final lines = <String>[
    _row([
      'vehicle', 'registration', 'from', 'to', 'km', 'litres',
      'cost_${book.currency.code}', 'km_per_litre', 'cost_per_km', 'driver',
      'yardstick_km_per_litre', 'yardstick_source', 'drop_percent',
      'excess_litres', 'flags', //
    ]),
  ];
  for (final report in reviewFleet(book)) {
    final v = report.vehicle;
    for (final t in report.tanks) {
      lines.add(
        _row([
          v.name,
          v.registration,
          isoMinute(t.start.at),
          isoMinute(t.end.at),
          '${t.km}',
          litresToDecimal(t.litresMl),
          minorToDecimal(t.costMinor),
          t.kmpl.toStringAsFixed(2),
          minorToDecimal(t.costPerKmMinor),
          t.driver,
          t.yardstickKmpl?.toStringAsFixed(2) ?? '',
          t.yardstickSource,
          t.dropPercent?.toStringAsFixed(1) ?? '',
          litresToDecimal(t.excessMl),
          _flagText(t.flags),
        ]),
      );
    }
  }
  return '${lines.join('\r\n')}\r\n';
}
