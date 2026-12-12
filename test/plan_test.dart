import 'package:flutter_test/flutter_test.dart';
import 'package:shift_alarm/features.dart';
import 'package:shift_alarm/plan.dart';

LeaveEntry leave(int uid, DateTime start, DateTime end, {String type = 'سنوية'}) =>
    LeaveEntry(uid: uid, start: start, end: end, type: type);

void main() {
  group('snooze repeats', () {
    test('one ring when there is no snooze', () {
      final first = DateTime(2026, 3, 1, 7, 0);
      expect(repeatTimes(first, 0, 3), [first]);
      expect(repeatTimes(first, 5, 0), [first]);
    });

    test('a follow-up per repeat, spaced by the snooze length', () {
      final first = DateTime(2026, 3, 1, 7, 0);
      expect(repeatTimes(first, 5, 2), [
        first,
        DateTime(2026, 3, 1, 7, 5),
        DateTime(2026, 3, 1, 7, 10),
      ]);
    });

    test('the repeat count is per alarm, not shared', () {
      final first = DateTime(2026, 3, 1, 7, 0);
      expect(repeatTimes(first, 10, 1).length, 2);
      expect(repeatTimes(first, 10, 3).length, 4);
    });
  });

  group('leave days', () {
    final leaves = [
      leave(1, DateTime(2026, 2, 1), DateTime(2026, 2, 5)),
      leave(2, DateTime(2026, 3, 10), DateTime(2026, 3, 10), type: 'مرضية'),
    ];

    test('a day inside the stretch counts, both ends included', () {
      expect(isLeaveDay(leaves, DateTime(2026, 2, 1, 6)), isTrue);
      expect(isLeaveDay(leaves, DateTime(2026, 2, 3, 23, 59)), isTrue);
      expect(isLeaveDay(leaves, DateTime(2026, 2, 5, 0, 1)), isTrue);
      expect(isLeaveDay(leaves, DateTime(2026, 3, 10)), isTrue);
    });

    test('a day outside does not', () {
      expect(isLeaveDay(leaves, DateTime(2026, 1, 31)), isFalse);
      expect(isLeaveDay(leaves, DateTime(2026, 2, 6)), isFalse);
      expect(isLeaveDay(leaves, DateTime(2026, 3, 11)), isFalse);
      expect(isLeaveDay(const [], DateTime(2026, 2, 3)), isFalse);
    });

    test('a leave is locked once its last day has passed', () {
      final entry = leave(3, DateTime(2026, 2, 1), DateTime(2026, 2, 5));
      expect(isLocked(entry, DateTime(2026, 2, 5, 23)), isFalse);
      expect(isLocked(entry, DateTime(2026, 2, 6)), isTrue);
    });
  });

  group('statistics', () {
    final leaves = [
      leave(1, DateTime(2026, 1, 30), DateTime(2026, 2, 2)), // 2 days in Jan, 2 in Feb
      leave(2, DateTime(2026, 2, 10), DateTime(2026, 2, 12), type: 'مرضية'),
      leave(3, DateTime(2025, 12, 30), DateTime(2026, 1, 1)), // 1 day in 2026
    ];

    test('days are counted inside the year, not by the whole entry', () {
      expect(leaveDaysInYear(leaves, 2026), 8);
      expect(leaveDaysInYear(leaves, 2025), 2);
    });

    test('by month', () {
      final months = leaveDaysByMonth(leaves, 2026);
      expect(months[0], 3); // 2 from the first entry + 1 from the last
      expect(months[1], 5);
      expect(months[2], 0);
    });

    test('by type', () {
      final byType = leaveDaysByType(leaves, 2026);
      expect(byType['سنوية'], 5);
      expect(byType['مرضية'], 3);
    });

    test('an entry that touches no day of the year adds nothing', () {
      final old = [leave(9, DateTime(2024, 5, 1), DateTime(2024, 5, 3))];
      expect(leaveDaysInYear(old, 2026), 0);
      expect(leaveDaysByType(old, 2026), isEmpty);
    });
  });
}
