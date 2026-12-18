import '../../finance/domain/money.dart';
import 'report_period.dart';
import 'statement.dart';
import 'statement_labels.dart';

const _bom = '\uFEFF';
const _eol = '\r\n';

/// Text cells that start with = + - @ (or a tab/return) can be run as formulas by
/// spreadsheets. A leading apostrophe keeps them as plain text.
String _guard(String v) => v.isNotEmpty && '=+-@\t\r'.contains(v[0]) ? "'$v" : v;

String _text(String v) {
  final safe = _guard(v);
  if (safe.contains(',') || safe.contains('"') || safe.contains('\n') || safe.contains('\r')) {
    return '"${safe.replaceAll('"', '""')}"';
  }
  return safe;
}

/// Numbers are written as plain decimals (no symbol, no thousands separator) so
/// spreadsheets can add them up. Empty when zero.
String _amount(int minor, String currency, {bool blankZero = true}) =>
    blankZero && minor == 0 ? '' : minorToPlain(minor, currency);

/// CSV for the statement.
///
/// [excel] adds what Excel needs to open the file correctly: a UTF-8 byte order
/// mark, a `sep=,` hint and a summary block above the table. The plain CSV is
/// just the table, ready to import elsewhere. Both use CRLF line ends.
String buildStatementCsv(Statement s, StatementLabels l, String lang, {bool excel = false}) {
  final c = s.currency;
  final out = StringBuffer();
  if (excel) out.write(_bom);
  if (excel) out.write('sep=,$_eol');

  void line(List<String> cells) => out.write('${cells.join(',')}$_eol');

  if (excel) {
    line([_text(l.title)]);
    line([_text(l.period), _text(formatRange(s.range, lang))]);
    line([_text(l.currency), _text(c)]);
    line([_text(l.account), _text(s.accountName ?? l.allAccounts)]);
    if ((s.userName ?? '').isNotEmpty) line([_text(l.preparedFor), _text(s.userName!)]);
    line([_text(l.opening), _amount(s.openingMinor, c, blankZero: false)]);
    line([_text(l.totalIncome), _amount(s.incomeMinor, c, blankZero: false)]);
    line([_text(l.totalExpenses), _amount(s.expenseMinor, c, blankZero: false)]);
    line([_text(l.netCashFlow), _amount(s.netMinor, c, blankZero: false)]);
    if (s.transferNetMinor != 0) line([_text(l.transfersNet), _amount(s.transferNetMinor, c, blankZero: false)]);
    line([_text(l.closing), _amount(s.closingMinor, c, blankZero: false)]);
    out.write(_eol);
  }

  line([
    for (final h in [
      l.date,
      l.time,
      l.description,
      l.category,
      l.type,
      l.account,
      l.income,
      l.expense,
      l.transfer,
      l.balance,
    ])
      _text(h),
  ]);

  for (final r in s.rows) {
    final t = r.tx;
    final local = t.occurredAt.toLocal();
    line([
      isoDate(local),
      isoTime(local),
      _text(statementRowTitle(r, lang, l)),
      _text(statementCategoryName(t.categoryId, lang, l)),
      _text(l.typeLabel(t.type)),
      _text(r.toAccountName == null ? r.accountName : '${r.accountName} \u2192 ${r.toAccountName}'),
      _amount(r.incomeMinor, c),
      _amount(r.expenseMinor, c),
      _amount(r.transferMinor, c),
      _amount(r.balanceMinor, c, blankZero: false),
    ]);
  }

  line([
    '',
    '',
    _text(l.totals),
    '',
    '',
    '',
    _amount(s.incomeMinor, c, blankZero: false),
    _amount(s.expenseMinor, c, blankZero: false),
    _amount(s.transferNetMinor, c, blankZero: false),
    _amount(s.closingMinor, c, blankZero: false),
  ]);
  return out.toString();
}
