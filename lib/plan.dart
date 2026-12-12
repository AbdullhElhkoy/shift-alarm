/// Pure scheduling and leave maths.
///
/// Everything here is a plain function over plain values, so the rules that
/// decide "does this alarm ring on a leave day" and "how many follow-ups does a
/// snooze produce" can be tested without a phone, a plugin or a widget tree.
library;

import 'features.dart';

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// The ring itself plus `repeats` snoozes, `snoozeMinutes` apart.
///
/// Snooze is not the system's: each follow-up is its own scheduled
/// notification, so it fires even when the app is closed.
List<DateTime> repeatTimes(DateTime first, int snoozeMinutes, int repeats) {
  final times = <DateTime>[first];
  if (snoozeMinutes <= 0 || repeats <= 0) return times;
  for (var i = 1; i <= repeats; i++) {
    times.add(first.add(Duration(minutes: snoozeMinutes * i)));
  }
  return times;
}

/// True when `day` falls inside a leave stretch, both ends included.
bool isLeaveDay(List<LeaveEntry> leaves, DateTime day) {
  final d = dateOnly(day);
  for (final leave in leaves) {
    if (!d.isBefore(dateOnly(leave.start)) && !d.isAfter(dateOnly(leave.end))) {
      return true;
    }
  }
  return false;
}

/// Leave is locked once its last day is behind us: it is a record, not a plan.
bool isLocked(LeaveEntry leave, DateTime today) =>
    dateOnly(leave.end).isBefore(dateOnly(today));

/// How many days of a leave fall inside [from]..[to], both included.
int daysWithin(LeaveEntry leave, DateTime from, DateTime to) {
  final start = dateOnly(leave.start).isAfter(dateOnly(from))
      ? dateOnly(leave.start)
      : dateOnly(from);
  final end = dateOnly(leave.end).isBefore(dateOnly(to))
      ? dateOnly(leave.end)
      : dateOnly(to);
  if (end.isBefore(start)) return 0;
  return end.difference(start).inDays + 1;
}

int leaveDaysInYear(List<LeaveEntry> leaves, int year) {
  final from = DateTime(year, 1, 1);
  final to = DateTime(year, 12, 31);
  return leaves.fold(0, (sum, leave) => sum + daysWithin(leave, from, to));
}

/// Days taken per month for one year, January first (index 0).
List<int> leaveDaysByMonth(List<LeaveEntry> leaves, int year) {
  final months = List<int>.filled(12, 0);
  for (var m = 1; m <= 12; m++) {
    final from = DateTime(year, m, 1);
    final to = DateTime(year, m + 1, 0);
    months[m - 1] = leaves.fold(0, (sum, leave) => sum + daysWithin(leave, from, to));
  }
  return months;
}

/// Days taken per leave type for one year.
Map<String, int> leaveDaysByType(List<LeaveEntry> leaves, int year) {
  final from = DateTime(year, 1, 1);
  final to = DateTime(year, 12, 31);
  final totals = <String, int>{};
  for (final leave in leaves) {
    final days = daysWithin(leave, from, to);
    if (days == 0) continue;
    totals[leave.type] = (totals[leave.type] ?? 0) + days;
  }
  return totals;
}
