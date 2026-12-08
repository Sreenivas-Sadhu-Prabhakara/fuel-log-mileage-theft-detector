/// Money, litres and odometer readings as exact integers.
///
/// Every amount is a whole number of **minor units** (paise, centavos) and
/// every volume a whole number of **millilitres**, both held in an `int`.
/// Adding up a year of receipts in `double` drifts; adding integers does not.
/// Only km/litre — a ratio shown to one decimal, never summed into money — is
/// ever a `double`.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// How a currency groups the digits to the left of the decimal point.
enum DigitGrouping {
  /// Last three digits, then groups of two: `12,34,567`.
  indian,

  /// Groups of three: `1,234,567`.
  western,
}

/// The two currencies the log supports. Both have 100 minor units.
enum Currency {
  inr('INR', '₹', DigitGrouping.indian),
  php('PHP', '₱', DigitGrouping.western);

  const Currency(this.code, this.symbol, this.grouping);

  final String code;
  final String symbol;
  final DigitGrouping grouping;

  static Currency fromCode(String? code) {
    for (final c in Currency.values) {
      if (c.code == code) return c;
    }
    return Currency.inr;
  }
}

/// Largest single receipt: 10,00,000.00 (₹ ten lakh / ₱ one million).
const int maxAmountMinor = 100000000;

/// Largest single fill: 2,000 litres — more than any truck tank, so anything
/// bigger is a slipped finger.
const int maxLitresMl = 2000000;

/// Largest odometer reading: 9,999,999 km.
const int maxOdometerKm = 9999999;

/// Groups [digits] (a string of `0`-`9` only) according to [grouping].
String groupDigits(String digits, DigitGrouping grouping) {
  if (digits.length <= 3) return digits;
  switch (grouping) {
    case DigitGrouping.western:
      return _groupFromRight(digits, 3);
    case DigitGrouping.indian:
      final last3 = digits.substring(digits.length - 3);
      final rest = digits.substring(0, digits.length - 3);
      return '${_groupFromRight(rest, 2)},$last3';
  }
}

String _groupFromRight(String digits, int size) {
  final out = <String>[];
  var end = digits.length;
  while (end > size) {
    out.insert(0, digits.substring(end - size, end));
    end -= size;
  }
  out.insert(0, digits.substring(0, end));
  return out.join(',');
}

/// `₹1,234.50`, `₱980`, `-₹12.05`. Paise shown only when non-zero.
String formatMoney(int minor, Currency currency) {
  final negative = minor < 0;
  final abs = negative ? -minor : minor;
  final major = groupDigits((abs ~/ 100).toString(), currency.grouping);
  final frac = abs % 100;
  final body = frac == 0 ? major : '$major.${frac.toString().padLeft(2, '0')}';
  return '${negative ? '-' : ''}${currency.symbol}$body';
}

/// `1234.50` — always two places, no symbol, for CSV files.
String minorToDecimal(int minor) => _scaledToString(minor, 2, trim: false);

/// `1234.5` — what goes back into an edit field.
String minorToInput(int minor) => _scaledToString(minor, 2, trim: true);

/// `45.23` for 45 230 ml: up to three places, trailing zeros dropped.
String formatLitres(int ml) => _scaledToString(ml, 3, trim: true);

/// `45.230` — always three places, for CSV files.
String litresToDecimal(int ml) => _scaledToString(ml, 3, trim: false);

/// `45,230` — whole kilometres with western grouping.
String formatKm(int km) =>
    '${km < 0 ? '-' : ''}${groupDigits(km.abs().toString(), DigitGrouping.western)}';

/// `4.6` — km per litre to one decimal place.
String formatKmpl(double kmpl) => kmpl.toStringAsFixed(1);

String _scaledToString(int value, int places, {required bool trim}) {
  final negative = value < 0;
  final abs = negative ? -value : value;
  var unit = 1;
  for (var i = 0; i < places; i++) {
    unit *= 10;
  }
  var frac = (abs % unit).toString().padLeft(places, '0');
  if (trim) frac = frac.replaceFirst(RegExp(r'0+$'), '');
  final body = frac.isEmpty ? '${abs ~/ unit}' : '${abs ~/ unit}.$frac';
  return '${negative ? '-' : ''}$body';
}

/// Reads a non-negative decimal such as `1,234.5` into an integer scaled by
/// 10^[places] (`places: 2` → minor units, `3` → millilitres, `0` → whole
/// km). Returns null for anything that is not a plain number, has more
/// decimal places than [places], or exceeds [max].
///
/// A longer fraction is refused rather than rounded: the receipt said what it
/// said, and a silently rounded figure is a figure nobody typed.
int? parseScaled(String raw, int places, {required int max}) {
  var s = raw.trim().replaceAll(',', '').replaceAll(' ', '');
  for (final marker in const ['₹', '₱', 'Rs.', 'Rs', 'rs.', 'rs', 'PHP']) {
    if (s.startsWith(marker)) {
      s = s.substring(marker.length);
      break;
    }
  }
  if (s.endsWith('/-')) s = s.substring(0, s.length - 2);
  final match = RegExp(r'^(\d+)(?:\.(\d*))?$').firstMatch(s);
  if (match == null) return null;
  final whole = match.group(1)!;
  final fracText = match.group(2) ?? '';
  if (fracText.length > places) return null;
  // Longer than any allowed value: refuse before int.parse can overflow.
  if (whole.replaceFirst(RegExp(r'^0+'), '').length > 12) return null;
  var unit = 1;
  for (var i = 0; i < places; i++) {
    unit *= 10;
  }
  final frac = fracText.isEmpty ? 0 : int.parse(fracText.padRight(places, '0'));
  final value = int.parse(whole) * unit + frac;
  return value > max ? null : value;
}

int? parseMoney(String raw) => parseScaled(raw, 2, max: maxAmountMinor);

int? parseLitres(String raw) => parseScaled(raw, 3, max: maxLitresMl);

int? parseOdometer(String raw) => parseScaled(raw, 0, max: maxOdometerKm);

/// km/litre typed as `4.5`, held as hundredths (450). Null if not 0.01–99.99.
int? parseKmplCenti(String raw) {
  final v = parseScaled(raw, 2, max: 9999);
  return (v == null || v == 0) ? null : v;
}

/// a ÷ b rounded half-up, for non-negative a and positive b.
int roundDiv(int a, int b) => (a + b ~/ 2) ~/ b;

/// Price of one litre in minor units, rounded to the nearest paisa/centavo.
int pricePerLitreMinor(int amountMinor, int litresMl) =>
    roundDiv(amountMinor * 1000, litresMl);
