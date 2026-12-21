import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../finance/domain/money.dart';
import '../domain/report_period.dart';
import '../domain/statement.dart';
import '../domain/statement_labels.dart';

/// The HP mark, same drawing as web/brand/symbol.svg and the in-app BrandMark.
const _markSvg = '''<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48"><rect width="48" height="48" rx="12" fill="#7C4DEB"/><path d="M25 13H29.5a5.5 5.5 0 0 1 0 11H25" fill="none" stroke-width="5" stroke-linecap="round" stroke-linejoin="round" stroke="#0B1526"/><path d="M14 13V35M25 13V35M14 24H25" fill="none" stroke-width="5" stroke-linecap="round" stroke-linejoin="round" stroke="#FFFFFF"/></svg>''';

const _navy = PdfColor.fromInt(0xFF0B1526);
const _emerald = PdfColor.fromInt(0xFF0B7A58);
/// Brand colour, matching the app's violet accent.
const _brand = PdfColor.fromInt(0xFF5B2FD0);
const _expenseRed = PdfColor.fromInt(0xFFB3363E);
const _grey = PdfColor.fromInt(0xFF55637A);
const _line = PdfColor.fromInt(0xFFE3E8F0);
const _panel = PdfColor.fromInt(0xFFF6F8FB);
const _mint = PdfColor.fromInt(0xFFD5F5E6);

/// Builds the statement PDF. Fonts are passed in (Inter, bundled with the app)
/// so that names, arrows and Kiswahili text render correctly.
Future<Uint8List> buildStatementPdf({
  required Statement statement,
  required StatementLabels labels,
  required String lang,
  required ByteData regularFont,
  required ByteData boldFont,
}) async {
  final s = statement;
  final c = s.currency;
  final base = pw.Font.ttf(regularFont);
  final bold = pw.Font.ttf(boldFont);
  final dateFormat = DateFormat('d MMM yyyy', lang);
  final stampFormat = DateFormat('d MMM yyyy, HH:mm', lang);
  String money(int v) => formatMinor(v, c, locale: lang);

  pw.TextStyle style(double size, {bool isBold = false, PdfColor color = _navy}) => pw.TextStyle(
        fontSize: size,
        color: color,
        fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
      );

  pw.Widget cell(String text, {bool right = false, bool isBold = false, PdfColor color = _navy, double size = 8.5}) =>
      pw.Container(
        alignment: right ? pw.Alignment.centerRight : pw.Alignment.centerLeft,
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
        child: pw.Text(text, style: style(size, isBold: isBold, color: color), maxLines: 3),
      );

  pw.Widget heading(String text) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 18, bottom: 8),
        child: pw.Text(text, style: style(12, isBold: true, color: _brand)),
      );

  pw.Widget summaryItem(String label, String value, {PdfColor color = _navy}) => pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(color: _panel, borderRadius: pw.BorderRadius.circular(8)),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(label, style: style(8, color: _grey)),
              pw.SizedBox(height: 4),
              pw.Text(value, style: style(11, isBold: true, color: color)),
            ],
          ),
        ),
      );

  pw.Widget twoColumnTable(List<List<String>> rows, List<String> header) => pw.Table(
        columnWidths: {
          0: const pw.FlexColumnWidth(3),
          for (var i = 1; i < header.length; i++) i: const pw.FlexColumnWidth(2),
        },
        border: const pw.TableBorder(horizontalInside: pw.BorderSide(color: _line, width: 0.5)),
        children: [
          pw.TableRow(
            repeat: true,
            decoration: const pw.BoxDecoration(color: _panel),
            children: [for (var i = 0; i < header.length; i++) cell(header[i], right: i > 0, isBold: true, color: _grey)],
          ),
          for (final r in rows)
            pw.TableRow(children: [for (var i = 0; i < r.length; i++) cell(r[i], right: i > 0)]),
        ],
      );

  List<pw.Widget> categorySection(String title, List<CategoryTotal> items, PdfColor barColor) {
    if (items.isEmpty) return const [];
    return [
      heading(title),
      for (final item in items)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 6),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(children: [
                pw.Expanded(child: pw.Text(statementCategoryName(item.categoryId, lang, labels), style: style(9))),
                pw.Text('${money(item.totalMinor)}  \u00B7  ${formatTenths(item.tenthsOfPercent)}', style: style(9, isBold: true)),
              ]),
              pw.SizedBox(height: 3),
              pw.Row(children: [
                pw.Expanded(
                  flex: item.tenthsOfPercent < 5 ? 5 : item.tenthsOfPercent,
                  child: pw.Container(height: 4, decoration: pw.BoxDecoration(color: barColor, borderRadius: pw.BorderRadius.circular(2))),
                ),
                pw.Expanded(flex: 1000 - (item.tenthsOfPercent < 5 ? 5 : item.tenthsOfPercent) + 1, child: pw.SizedBox()),
              ]),
            ],
          ),
        ),
    ];
  }

  final showTransfer = s.hasTransferEffect;
  final widths = <int, pw.TableColumnWidth>{
    0: const pw.FixedColumnWidth(56),
    1: const pw.FlexColumnWidth(3.2),
    2: const pw.FlexColumnWidth(1.7),
    3: const pw.FlexColumnWidth(1.5),
    4: const pw.FlexColumnWidth(1.6),
    5: const pw.FlexColumnWidth(1.6),
    if (showTransfer) 6: const pw.FlexColumnWidth(1.6),
    if (showTransfer) 7: const pw.FlexColumnWidth(1.8) else 6: const pw.FlexColumnWidth(1.8),
  };

  final headerCells = [
    labels.date,
    labels.description,
    labels.category,
    labels.type,
    labels.income,
    labels.expense,
    if (showTransfer) labels.transfer,
    labels.balance,
  ];

  pw.TableRow txRow(StatementRow r) {
    final t = r.tx;
    return pw.TableRow(
      children: [
        cell(dateFormat.format(t.occurredAt.toLocal())),
        cell(statementRowTitle(r, lang, labels)),
        cell(statementCategoryName(t.categoryId, lang, labels)),
        cell(labels.typeLabel(t.type)),
        cell(r.incomeMinor == 0 ? '' : money(r.incomeMinor), right: true, color: _emerald),
        cell(r.expenseMinor == 0 ? '' : money(r.expenseMinor), right: true, color: _expenseRed),
        if (showTransfer) cell(r.transferMinor == 0 ? '' : money(r.transferMinor), right: true),
        cell(money(r.balanceMinor), right: true, isBold: true),
      ],
    );
  }

  final doc = pw.Document(
    title: '${labels.title} ${formatRange(s.range, lang)}',
    author: 'HipoPesa',
    creator: 'HipoPesa',
    theme: pw.ThemeData.withFont(base: base, bold: bold),
  );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(34, 36, 34, 44),
      header: (ctx) => ctx.pageNumber == 1
          ? pw.SizedBox()
          : pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 10),
              child: pw.Row(children: [
                pw.Text('HipoPesa', style: style(9, isBold: true, color: _brand)),
                pw.Spacer(),
                pw.Text('${labels.title} \u00B7 ${formatRange(s.range, lang)}', style: style(8, color: _grey)),
              ]),
            ),
      footer: (ctx) => pw.Container(
        padding: const pw.EdgeInsets.only(top: 6),
        decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: _line, width: 0.5))),
        child: pw.Row(children: [
          pw.Expanded(
            child: pw.Text('HipoPesa  \u00B7  ${labels.generatedOn} ${stampFormat.format(s.generatedAt)}', style: style(7.5, color: _grey)),
          ),
          pw.Text(labels.pageOf(ctx.pageNumber, ctx.pagesCount), style: style(7.5, color: _grey)),
        ]),
      ),
      build: (ctx) => [
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.SvgImage(svg: _markSvg, width: 34, height: 34),
          pw.SizedBox(width: 10),
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text('HipoPesa', style: style(15, isBold: true)),
              pw.Text(labels.title, style: style(10, color: _grey)),
            ]),
          ),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            pw.Text(formatRange(s.range, lang), style: style(11, isBold: true)),
            pw.Text('${labels.currency}: $c', style: style(8.5, color: _grey)),
          ]),
        ]),
        pw.SizedBox(height: 14),
        pw.Container(
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(color: _mint, borderRadius: pw.BorderRadius.circular(8)),
          child: pw.Row(children: [
            if ((s.userName ?? '').isNotEmpty)
              pw.Expanded(child: pw.Text('${labels.preparedFor}: ${s.userName}', style: style(9, isBold: true))),
            pw.Expanded(child: pw.Text('${labels.account}: ${s.accountName ?? labels.allAccounts}', style: style(9))),
            pw.Expanded(
              child: pw.Text('${labels.generatedOn}: ${stampFormat.format(s.generatedAt)}', style: style(9), textAlign: pw.TextAlign.right),
            ),
          ]),
        ),
        heading(labels.summary),
        pw.Row(children: [
          summaryItem(labels.opening, money(s.openingMinor)),
          pw.SizedBox(width: 8),
          summaryItem(labels.totalIncome, money(s.incomeMinor), color: _emerald),
          pw.SizedBox(width: 8),
          summaryItem(labels.totalExpenses, money(s.expenseMinor), color: _expenseRed),
        ]),
        pw.SizedBox(height: 8),
        pw.Row(children: [
          summaryItem(labels.netCashFlow, money(s.netMinor), color: s.netMinor < 0 ? _expenseRed : _emerald),
          pw.SizedBox(width: 8),
          if (s.transferNetMinor != 0) ...[summaryItem(labels.transfersNet, money(s.transferNetMinor)), pw.SizedBox(width: 8)],
          summaryItem(labels.closing, money(s.closingMinor)),
        ]),
        heading(labels.transactions),
        if (s.isEmpty)
          pw.Text(labels.noTransactions, style: style(9, color: _grey))
        else
          pw.Table(
            columnWidths: widths,
            border: const pw.TableBorder(horizontalInside: pw.BorderSide(color: _line, width: 0.5)),
            children: [
              pw.TableRow(
                repeat: true,
                decoration: const pw.BoxDecoration(color: _panel),
                children: [
                  for (var i = 0; i < headerCells.length; i++)
                    cell(headerCells[i], right: i >= 4, isBold: true, color: _grey, size: 8),
                ],
              ),
              for (final r in s.rows) txRow(r),
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: _panel),
                children: [
                  cell(''),
                  cell(labels.totals, isBold: true),
                  cell(''),
                  cell(''),
                  cell(money(s.incomeMinor), right: true, isBold: true, color: _emerald),
                  cell(money(s.expenseMinor), right: true, isBold: true, color: _expenseRed),
                  if (showTransfer) cell(money(s.transferNetMinor), right: true, isBold: true),
                  cell(money(s.closingMinor), right: true, isBold: true),
                ],
              ),
            ],
          ),
        ...categorySection(labels.spendingByCategory, s.expenseByCategory, _expenseRed),
        ...categorySection(labels.incomeBreakdown, s.incomeByCategory, _emerald),
        if (s.daily.isNotEmpty) ...[
          heading(labels.dailyTotals),
          twoColumnTable(
            [
              for (final d in s.daily)
                [dateFormat.format(d.date), money(d.incomeMinor), money(d.expenseMinor), money(d.netMinor)],
            ],
            [labels.date, labels.income, labels.expense, labels.netCashFlow],
          ),
        ],
        if (s.budgets.isNotEmpty) ...[
          heading(labels.budgetPerformance),
          twoColumnTable(
            [
              for (final b in s.budgets)
                [
                  statementCategoryName(b.category, lang, labels),
                  money(b.limitMinor),
                  money(b.spentMinor),
                  money(b.remainingMinor),
                ],
            ],
            [labels.category, labels.budgetLimit, labels.budgetSpent, labels.budgetRemaining],
          ),
        ],
        if (s.savings.isNotEmpty) ...[
          heading(labels.savingsSummary),
          twoColumnTable(
            [
              for (final a in s.savings) [a.name, money(a.openingMinor), money(a.closingMinor)],
            ],
            [labels.account, labels.opening, labels.closing],
          ),
        ],
        pw.SizedBox(height: 18),
        pw.Text(labels.disclaimer, style: style(7.5, color: _grey)),
      ],
    ),
  );

  return doc.save();
}
