import 'package:intl/intl.dart';

/// Reporting periods.
///
/// Time rules (documented so statements are reproducible):
/// - Every boundary is midnight in the device's local time zone.
/// - A range includes its first day and its last day: [from] is inclusive and
///   [toExclusive] is the midnight AFTER the last day.
/// - Weeks run Monday to Sunday.
/// - "Last 7 days" and "Last 30 days" include today.
enum ReportPreset {
  today,
  yesterday,
  last7Days,
  last30Days,
  thisWeek,
  lastWeek,
  thisMonth,
  lastMonth,
  thisYear,
  lastYear,
  custom,
}

class ReportRange {
  const ReportRange({required this.from, required this.toExclusive});

  final DateTime from;
  final DateTime toExclusive;

  /// The last calendar day covered, for display.
  DateTime get lastDay => DateTime(toExclusive.year, toExclusive.month, toExclusive.day - 1);

  bool contains(DateTime t) => !t.isBefore(from) && t.isBefore(toExclusive);

  /// True when the whole range sits inside one calendar month.
  bool get withinOneMonth => from.year == lastDay.year && from.month == lastDay.month;

  @override
  bool operator ==(Object other) =>
      other is ReportRange && other.from == from && other.toExclusive == toExclusive;

  @override
  int get hashCode => Object.hash(from, toExclusive);
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Resolves [preset] relative to [now]. Returns null for a custom range that
/// has no start or end yet. A custom range given backwards is put in order.
ReportRange? resolveRange(
  ReportPreset preset,
  DateTime now, {
  DateTime? customStart,
  DateTime? customEnd,
}) {
  final today = dateOnly(now);
  DateTime day(int offset) => DateTime(today.year, today.month, today.day + offset);
  final mondayOffset = -(today.weekday - DateTime.monday);

  switch (preset) {
    case ReportPreset.today:
      return ReportRange(from: today, toExclusive: day(1));
    case ReportPreset.yesterday:
      return ReportRange(from: day(-1), toExclusive: today);
    case ReportPreset.last7Days:
      return ReportRange(from: day(-6), toExclusive: day(1));
    case ReportPreset.last30Days:
      return ReportRange(from: day(-29), toExclusive: day(1));
    case ReportPreset.thisWeek:
      return ReportRange(from: day(mondayOffset), toExclusive: day(mondayOffset + 7));
    case ReportPreset.lastWeek:
      return ReportRange(from: day(mondayOffset - 7), toExclusive: day(mondayOffset));
    case ReportPreset.thisMonth:
      return ReportRange(from: DateTime(today.year, today.month), toExclusive: DateTime(today.year, today.month + 1));
    case ReportPreset.lastMonth:
      return ReportRange(from: DateTime(today.year, today.month - 1), toExclusive: DateTime(today.year, today.month));
    case ReportPreset.thisYear:
      return ReportRange(from: DateTime(today.year), toExclusive: DateTime(today.year + 1));
    case ReportPreset.lastYear:
      return ReportRange(from: DateTime(today.year - 1), toExclusive: DateTime(today.year));
    case ReportPreset.custom:
      if (customStart == null || customEnd == null) return null;
      var start = dateOnly(customStart);
      var end = dateOnly(customEnd);
      if (end.isBefore(start)) (start, end) = (end, start);
      return ReportRange(from: start, toExclusive: DateTime(end.year, end.month, end.day + 1));
  }
}

String formatRange(ReportRange range, String languageCode) {
  final f = DateFormat.yMMMd(languageCode);
  final first = f.format(range.from);
  final last = f.format(range.lastDay);
  return first == last ? first : '$first \u2013 $last';
}

String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String isoTime(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
