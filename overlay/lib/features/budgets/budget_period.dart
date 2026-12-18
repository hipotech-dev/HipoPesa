import '../reports/domain/report_period.dart' show ReportRange, dateOnly;

/// How long a budget runs.
///
/// Time rules (same as statements, so the two always agree):
/// - Boundaries are midnight in the device's local time zone.
/// - A window includes its first and last day; [ReportRange.toExclusive] is the
///   midnight after the last day.
/// - Weeks run Monday to Sunday.
/// - Daily, weekly and monthly budgets repeat: the same limit applies to every
///   day, week or month. A custom budget has fixed start and end dates.
enum BudgetPeriod { daily, weekly, monthly, custom }

/// The window of days a budget covers when viewed at [reference].
///
/// For custom budgets the window is fixed by [start] and [end] (put in order if
/// given backwards) and [reference] is ignored. If a custom budget has no
/// dates, the day of [reference] is returned so callers never crash.
ReportRange windowFor(BudgetPeriod period, DateTime reference, {DateTime? start, DateTime? end}) {
  final day = dateOnly(reference);
  switch (period) {
    case BudgetPeriod.daily:
      return ReportRange(from: day, toExclusive: DateTime(day.year, day.month, day.day + 1));
    case BudgetPeriod.weekly:
      final monday = DateTime(day.year, day.month, day.day - (day.weekday - DateTime.monday));
      return ReportRange(from: monday, toExclusive: DateTime(monday.year, monday.month, monday.day + 7));
    case BudgetPeriod.monthly:
      return ReportRange(from: DateTime(day.year, day.month), toExclusive: DateTime(day.year, day.month + 1));
    case BudgetPeriod.custom:
      if (start == null || end == null) {
        return ReportRange(from: day, toExclusive: DateTime(day.year, day.month, day.day + 1));
      }
      var first = dateOnly(start);
      var last = dateOnly(end);
      if (last.isBefore(first)) (first, last) = (last, first);
      return ReportRange(from: first, toExclusive: DateTime(last.year, last.month, last.day + 1));
  }
}

/// Moves [reference] [steps] periods forward (positive) or back (negative) for
/// the history arrows. Monthly moves land on the 1st so 31 Jan + 1 is February,
/// never March. Custom budgets do not move.
DateTime shiftReference(BudgetPeriod period, DateTime reference, int steps) {
  final day = dateOnly(reference);
  switch (period) {
    case BudgetPeriod.daily:
      return DateTime(day.year, day.month, day.day + steps);
    case BudgetPeriod.weekly:
      return DateTime(day.year, day.month, day.day + 7 * steps);
    case BudgetPeriod.monthly:
      return DateTime(day.year, day.month + steps);
    case BudgetPeriod.custom:
      return day;
  }
}

/// Number of calendar days in [window]. Counted with UTC dates so a daylight
/// saving change inside the window cannot make a day 23 or 25 hours long.
int windowDays(ReportRange window) {
  final from = DateTime.utc(window.from.year, window.from.month, window.from.day);
  final to = DateTime.utc(window.toExclusive.year, window.toExclusive.month, window.toExclusive.day);
  return to.difference(from).inDays;
}

enum BudgetPhase { upcoming, active, ended }

BudgetPhase phaseOf(ReportRange window, DateTime now) {
  if (now.isBefore(window.from)) return BudgetPhase.upcoming;
  if (!now.isBefore(window.toExclusive)) return BudgetPhase.ended;
  return BudgetPhase.active;
}

/// What can still be spent each day for the rest of an ACTIVE window, counting
/// today. Null when the window is not active, nothing is left, or only today
/// remains (the "left" figure already says it).
int? perDayLeftMinor({
  required int remainingMinor,
  required ReportRange window,
  required DateTime now,
}) {
  if (remainingMinor <= 0 || phaseOf(window, now) != BudgetPhase.active) return null;
  final today = dateOnly(now);
  final daysLeft = windowDays(ReportRange(from: today, toExclusive: window.toExclusive));
  if (daysLeft <= 1) return null;
  return remainingMinor ~/ daysLeft;
}
