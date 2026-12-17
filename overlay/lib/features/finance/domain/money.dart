import 'package:intl/intl.dart';

/// Money is always an integer count of minor units (e.g. cents). Never a double.
/// Amounts are limited to 13 whole digits so they stay exact on web (53-bit integers).
class CurrencyInfo {
  const CurrencyInfo(this.code, this.decimals, this.symbol);
  final String code;
  final int decimals;
  final String symbol;
}

const supportedCurrencies = <CurrencyInfo>[
  CurrencyInfo('TZS', 0, 'TSh'),
  CurrencyInfo('USD', 2, r'$'),
  CurrencyInfo('EUR', 2, '\u20AC'),
  CurrencyInfo('GBP', 2, '\u00A3'),
  CurrencyInfo('KES', 2, 'KSh'),
  CurrencyInfo('UGX', 0, 'USh'),
  CurrencyInfo('RWF', 0, 'RF'),
  CurrencyInfo('ZAR', 2, 'R'),
];

CurrencyInfo currencyInfo(String code) {
  for (final c in supportedCurrencies) {
    if (c.code == code) return c;
  }
  return CurrencyInfo(code, 2, code);
}

int _pow10(int n) {
  var result = 1;
  for (var i = 0; i < n; i++) {
    result *= 10;
  }
  return result;
}

/// Parses user input such as "2,500" or "12.50" into minor units without any
/// floating-point arithmetic. Returns null when the input is not a valid,
/// non-negative amount for the currency (e.g. too many decimal places).
int? parseMinor(String input, String currency) {
  final decimals = currencyInfo(currency).decimals;
  final cleaned = input.trim().replaceAll(',', '').replaceAll(' ', '');
  final pattern = decimals == 0 ? RegExp(r'^\d{1,13}$') : RegExp('^\\d{1,13}(\\.\\d{1,$decimals})?\$');
  if (!pattern.hasMatch(cleaned)) return null;
  final parts = cleaned.split('.');
  final whole = int.parse(parts[0]);
  var fraction = 0;
  if (decimals > 0) {
    final f = parts.length > 1 ? parts[1] : '';
    fraction = int.parse(f.padRight(decimals, '0'));
  }
  return whole * _pow10(decimals) + fraction;
}

/// Plain editable text for an amount (no symbol, no grouping), e.g. 1250 USD -> "12.50".
String minorToPlain(int minor, String currency) {
  final decimals = currencyInfo(currency).decimals;
  final negative = minor < 0;
  final abs = minor.abs();
  final p = _pow10(decimals);
  final whole = abs ~/ p;
  final text = decimals == 0 ? '$whole' : '$whole.${(abs % p).toString().padLeft(decimals, '0')}';
  return negative ? '-$text' : text;
}

/// Display text such as "TSh 2,500" or "$1,234.56". Exact: uses integer maths only.
String formatMinor(int minor, String currency, {String locale = 'en'}) {
  final info = currencyInfo(currency);
  final negative = minor < 0;
  final abs = minor.abs();
  final p = _pow10(info.decimals);
  final whole = NumberFormat.decimalPattern(locale).format(abs ~/ p);
  final fraction = info.decimals == 0 ? '' : '.${(abs % p).toString().padLeft(info.decimals, '0')}';
  final separator = info.symbol.length <= 1 ? '' : ' ';
  return '${negative ? '-' : ''}${info.symbol}$separator$whole$fraction';
}
