/// The newer parts of the app: alarm behaviour, reminders and the leave log.
///
/// They live here rather than in models.dart so the shift-rotation model that
/// everything already depends on stays untouched.
library;

const leaveTypeNames = ['سنوية', 'مرضية', 'عارضة', 'بدون أجر'];

/// How an alarm behaves after it rings: a follow-up notification (snooze) and
/// how many times that follow-up repeats before the alarm gives up.
class AlarmSettings {
  int snoozeMinutes;
  int repeats;

  /// A sound chosen from the phone. Android binds a channel's sound when the
  /// channel is created, so the channel id carries a hash of this value.
  String? soundUri;

  AlarmSettings({this.snoozeMinutes = 5, this.repeats = 1, this.soundUri});

  bool get canSnooze => snoozeMinutes > 0 && repeats > 0;

  String get soundLabel =>
      soundUri == null ? 'نغمة المنبه الافتراضية' : 'نغمة من الموبايل';

  Map<String, dynamic> toJson() => {
        'snoozeMinutes': snoozeMinutes,
        'repeats': repeats,
        'soundUri': soundUri,
      };

  factory AlarmSettings.fromJson(Map<String, dynamic> j) => AlarmSettings(
        snoozeMinutes: (j['snoozeMinutes'] as int?) ?? 5,
        repeats: (j['repeats'] as int?) ?? 1,
        soundUri: j['soundUri'] as String?,
      );
}

/// A one-off reminder: a title, a time, an optional note. Not a shift alarm.
class Reminder {
  int uid;
  String title;
  String note;
  int hour;
  int minute;
  bool enabled;

  /// A reminder rings once. Once its moment has passed it is done, and only an
  /// edit (a new time) arms it again.
  bool done;

  Reminder({
    required this.uid,
    required this.title,
    this.note = '',
    required this.hour,
    required this.minute,
    this.enabled = true,
    this.done = false,
  });

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'title': title,
        'note': note,
        'hour': hour,
        'minute': minute,
        'enabled': enabled,
        'done': done,
      };

  factory Reminder.fromJson(Map<String, dynamic> j) => Reminder(
        uid: j['uid'] as int,
        title: j['title'] as String? ?? '',
        note: j['note'] as String? ?? '',
        hour: j['hour'] as int? ?? 9,
        minute: j['minute'] as int? ?? 0,
        enabled: j['enabled'] as bool? ?? true,
        done: j['done'] as bool? ?? false,
      );
}

/// One stretch of leave, from a start date to an end date (both included).
class LeaveEntry {
  int uid;
  DateTime start;
  DateTime end;
  String type;
  String note;

  LeaveEntry({
    required this.uid,
    required this.start,
    required this.end,
    required this.type,
    this.note = '',
  });

  /// Days covered, both ends included.
  int get days => _dateOnly(end).difference(_dateOnly(start)).inDays + 1;

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'start': _dateOnly(start).toIso8601String(),
        'end': _dateOnly(end).toIso8601String(),
        'type': type,
        'note': note,
      };

  factory LeaveEntry.fromJson(Map<String, dynamic> j) => LeaveEntry(
        uid: j['uid'] as int,
        start: DateTime.parse(j['start'] as String),
        end: DateTime.parse(j['end'] as String),
        type: j['type'] as String? ?? leaveTypeNames.first,
        note: j['note'] as String? ?? '',
      );
}

/// A date with the time dropped, so "today" and "the 5th" compare cleanly.
DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
