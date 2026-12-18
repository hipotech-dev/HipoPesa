import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../finance/presentation/format_helpers.dart';
import '../data/file_saver.dart';
import '../data/statement_pdf.dart';
import '../domain/statement.dart';
import '../domain/statement_csv.dart';
import '../domain/statement_labels.dart';
import 'statement_labels_l10n.dart';

enum _Action { pdf, csv, excel, share, print }

/// Download, export, share and print buttons for one statement.
class StatementActionBar extends StatefulWidget {
  const StatementActionBar({super.key, required this.statement});
  final Statement statement;

  @override
  State<StatementActionBar> createState() => _StatementActionBarState();
}

class _StatementActionBarState extends State<StatementActionBar> {
  _Action? _busy;


  Future<void> _run(_Action action) async {
    if (_busy != null) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final lang = languageCodeOf(context);
    final labels = statementLabelsFor(l10n);
    final s = widget.statement;
    setState(() => _busy = action);

    void say(String text) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));
    }

    try {
      switch (action) {
        case _Action.csv:
        case _Action.excel:
          final text = buildStatementCsv(s, labels, lang, excel: action == _Action.excel);
          final name = statementFileName(s, 'csv');
          await saveFile(name, Uint8List.fromList(utf8.encode(text)), 'text/csv;charset=utf-8');
          say(l10n.exportReady(name));
        case _Action.pdf:
        case _Action.share:
        case _Action.print:
          final bytes = await _pdf(s, labels, lang);
          final name = statementFileName(s, 'pdf');
          if (action == _Action.pdf) {
            await saveFile(name, bytes, 'application/pdf');
            say(l10n.exportReady(name));
          } else if (action == _Action.share) {
            final outcome = await shareFile(name, bytes, 'application/pdf', l10n.stmtTitle);
            if (outcome == ShareOutcome.unsupported) {
              await saveFile(name, bytes, 'application/pdf');
              say(l10n.shareFallback);
            }
          } else {
            await Printing.layoutPdf(onLayout: (_) async => bytes, name: name);
          }
      }
    } catch (_) {
      say(action == _Action.print ? l10n.printFailed : l10n.exportFailed);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<Uint8List> _pdf(Statement s, StatementLabels labels, String lang) async => buildStatementPdf(
        statement: s,
        labels: labels,
        lang: lang,
        regularFont: await rootBundle.load('assets/fonts/Inter-Regular.ttf'),
        boldFont: await rootBundle.load('assets/fonts/Inter-Bold.ttf'),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget button(_Action a, IconData icon, String label, {bool primary = false}) {
      final busy = _busy == a;
      final onPressed = _busy == null ? () => _run(a) : null;
      final iconWidget = busy
          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : Icon(icon, size: 18);
      return primary
          ? FilledButton.icon(onPressed: onPressed, icon: iconWidget, label: Text(label))
          : OutlinedButton.icon(onPressed: onPressed, icon: iconWidget, label: Text(label));
    }

    return Wrap(
      spacing: Space.sm,
      runSpacing: Space.sm,
      children: [
        button(_Action.pdf, Icons.picture_as_pdf_outlined, l10n.downloadPdf, primary: true),
        button(_Action.csv, Icons.table_chart_outlined, l10n.exportCsv),
        button(_Action.excel, Icons.grid_on_outlined, l10n.exportExcelCsv),
        button(_Action.share, Icons.ios_share, l10n.shareStatement),
        button(_Action.print, Icons.print_outlined, l10n.printStatement),
      ],
    );
  }
}
