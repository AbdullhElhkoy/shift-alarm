import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import 'features.dart';
import 'models.dart';
import 'notifications.dart';
import 'plan.dart';
import 'prayer.dart';

class Upcoming {
  final tz.TZDateTime when;
  final String title;
  final String kind; // alarm | zikr | prayer
  final String body;
  Upcoming(this.when, this.title, this.kind, this.body);
}

class AppState extends ChangeNotifier {
  late SharedPreferences _sp;

  String team = 'A';
  DateTime? startDate;
  int startShift = 0; // وردية يوم البداية
  int startDay = 0; // 0 = اليوم الأول من اليومين، 1 = الثاني
  int cityIndex = 1;
  int prayerBefore = 10;
  bool prayerEnabled = true;
  List<bool> prayerOn = [true, true, true, true, true];
  List<Rule> rules = [];
  List<Reminder> reminders = [];
  List<LeaveEntry> leaves = [];
  AlarmSettings alarm = AlarmSettings();
  List<Upcoming> upcoming = [];
  String status = '';

  bool _busy = false;
  bool _again = false;

  List<Rule> _defaults() => [
        Rule(uid: 1, label: 'استيقاظ للصباحية', offset: -90, shifts: [0]),
        Rule(uid: 2, label: 'استيقاظ للمسائية', offset: -120, shifts: [1]),
        Rule(uid: 3, label: 'استيقاظ لليلية', offset: -180, shifts: [2]),
      ];

  Future<void> load() async {
    _sp = await SharedPreferences.getInstance();
    team = _sp.getString('team') ?? 'A';
    final sd = _sp.getInt('startDate');
    if (sd != null) startDate = DateTime.fromMillisecondsSinceEpoch(sd);
    startShift = _sp.getInt('startShift') ?? 0;
    startDay = _sp.getInt('startDay') ?? 0;
    cityIndex = _sp.getInt('city') ?? 1;
    prayerBefore = _sp.getInt('prayerBefore') ?? 10;
    prayerEnabled = _sp.getBool('prayerEnabled') ?? true;
    final po = _sp.getString('prayerOn');
    if (po != null) {
      final l = (jsonDecode(po) as List).map((e) => e == true).toList();
      if (l.length == 5) prayerOn = l;
    }
    final r = _sp.getString('rules');
    if (r != null) {
      rules = (jsonDecode(r) as List)
          .map((e) => Rule.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } else {
      rules = _defaults();
    }
    final a = _sp.getString('alarm');
    if (a != null) {
      alarm = AlarmSettings.fromJson(Map<String, dynamic>.from(jsonDecode(a) as Map));
    }
    final rem = _sp.getString('reminders');
    if (rem != null) {
      reminders = (jsonDecode(rem) as List)
          .map((e) => Reminder.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    final lv = _sp.getString('leaves');
    if (lv != null) {
      leaves = (jsonDecode(lv) as List)
          .map((e) => LeaveEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
  }

  int get nextUid {
    final used = <int>{
      ...rules.map((r) => r.uid),
      ...reminders.map((r) => r.uid),
      ...leaves.map((l) => l.uid),
    };
    var id = 1;
    while (used.contains(id)) {
      id++;
    }
    return id;
  }

  bool isLeave(DateTime day) => isLeaveDay(leaves, day);

  /// A leave entry is a record once its last day has passed: no edits, no
  /// deletes. Returns true when it was removed.
  bool removeLeave(LeaveEntry leave) {
    if (isLocked(leave, DateTime.now())) return false;
    leaves.removeWhere((l) => l.uid == leave.uid);
    change(() {});
    return true;
  }

  bool saveLeave(LeaveEntry leave) {
    final existing = leaves.where((l) => l.uid == leave.uid).firstOrNull;
    if (existing != null && isLocked(existing, DateTime.now())) return false;
    final i = leaves.indexWhere((l) => l.uid == leave.uid);
    if (i >= 0) {
      leaves[i] = leave;
    } else {
      leaves.add(leave);
    }
    change(() {});
    return true;
  }

  void upsertReminder(Reminder reminder) {
    final i = reminders.indexWhere((r) => r.uid == reminder.uid);
    if (i >= 0) {
      reminders[i] = reminder;
    } else {
      reminders.add(reminder);
    }
    change(() {});
  }

  void removeReminder(Reminder reminder) {
    reminders.removeWhere((r) => r.uid == reminder.uid);
    change(() {});
  }

  Future<void> _persist() async {
    await _sp.setString('team', team);
    if (startDate != null) await _sp.setInt('startDate', startDate!.millisecondsSinceEpoch);
    await _sp.setInt('startShift', startShift);
    await _sp.setInt('startDay', startDay);
    await _sp.setInt('city', cityIndex);
    await _sp.setInt('prayerBefore', prayerBefore);
    await _sp.setBool('prayerEnabled', prayerEnabled);
    await _sp.setString('prayerOn', jsonEncode(prayerOn));
    await _sp.setString('rules', jsonEncode(rules.map((e) => e.toJson()).toList()));
    await _sp.setString('alarm', jsonEncode(alarm.toJson()));
    await _sp.setString('reminders', jsonEncode(reminders.map((e) => e.toJson()).toList()));
    await _sp.setString('leaves', jsonEncode(leaves.map((e) => e.toJson()).toList()));
  }

  void change(VoidCallback fn) {
    fn();
    _persist();
    notifyListeners();
    reschedule();
  }

  void upsert(Rule r) {
    final i = rules.indexWhere((e) => e.uid == r.uid);
    if (i >= 0) {
      rules[i] = r;
    } else {
      rules.add(r);
    }
    change(() {});
  }

  void remove(Rule r) {
    rules.removeWhere((e) => e.uid == r.uid);
    change(() {});
  }

  /// 0 صباحي، 1 مسائي، 2 ليلي، 3 إجازة، أو null لو لم تُحدد البداية
  int? shiftOf(DateTime d) {
    final sd = startDate;
    if (sd == null) return null;
    final origin = DateTime.utc(sd.year, sd.month, sd.day)
        .subtract(Duration(days: startShift * 2 + startDay));
    final day = DateTime.utc(d.year, d.month, d.day);
    final diff = day.difference(origin).inDays;
    final idx = ((diff % 8) + 8) % 8;
    return idx ~/ 2;
  }

  Future<void> reschedule() async {
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      do {
        _again = false;
        await _run();
      } while (_again);
    } finally {
      _busy = false;
    }
  }

  Future<void> _run() async {
    final loc = tz.local;
    final now = tz.TZDateTime.now(loc);
    final items = <Upcoming>[];

    for (int i = 0; i < 14; i++) {
      final d = DateTime(now.year, now.month, now.day + i);
      final st = shiftOf(d);
      for (final r in rules) {
        if (!r.enabled) continue;
        tz.TZDateTime when;
        if (r.relative) {
          if (st == null || st == 3 || !r.shifts.contains(st)) continue;
          final base = r.fromStart ? shiftStart[st] : shiftEnd[st];
          when = tz.TZDateTime(loc, d.year, d.month, d.day, 0, base + r.offset);
        } else {
          final applies = st == null ? r.shifts.length >= 4 : r.shifts.contains(st);
          if (!applies) continue;
          when = tz.TZDateTime(loc, d.year, d.month, d.day, r.hour, r.minute);
        }
        if (when.isBefore(now)) continue;
        // a leave day is a day off: no shift alarm rings on it
        if (!r.isZikr && isLeave(d)) continue;
        final title = r.label.isEmpty ? (r.isZikr ? 'ذكر' : 'منبه') : r.label;
        final body = r.isZikr
            ? r.body
            : (st == null ? '' : 'وردية ${shiftNames[st]} ${shiftHours[st]}');
        items.add(Upcoming(when, title, r.isZikr ? 'zikr' : 'alarm', body));
      }
    }

    // reminders ring once. A reminder whose time has already gone today is
    // marked done and never rings again until somebody gives it a new time.
    var remindersChanged = false;
    for (final reminder in reminders) {
      if (!reminder.enabled || reminder.done) continue;
      final when = tz.TZDateTime(
          loc, now.year, now.month, now.day, reminder.hour, reminder.minute);
      if (!when.isAfter(now)) {
        reminder.done = true;
        remindersChanged = true;
        continue;
      }
      items.add(Upcoming(when, reminder.title, 'reminder', reminder.note));
    }
    if (remindersChanged) {
      await _sp.setString('reminders', jsonEncode(reminders.map((e) => e.toJson()).toList()));
    }

    int prayerCount = 0;
    if (prayerEnabled) {
      final c = cities[cityIndex];
      for (int i = 0; i < 7; i++) {
        final d = DateTime(now.year, now.month, now.day + i);
        for (int p = 0; p < 5; p++) {
          if (!prayerOn[p]) continue;
          final t = await PrayerService.time(d, prayerKeys[p], c);
          if (t == null) continue;
          final when = t.subtract(Duration(minutes: prayerBefore));
          if (when.isBefore(now)) continue;
          final title = prayerBefore == 0
              ? 'حان وقت صلاة ${prayerAr[p]}'
              : 'باقي ${fmtDuration(prayerBefore)} على صلاة ${prayerAr[p]}';
          items.add(Upcoming(when, title, 'prayer', ''));
          prayerCount++;
        }
      }
    }

    items.sort((a, b) => a.when.compareTo(b.when));
    final list = items.take(450).toList();

    await NotificationService.cancelAll();
    int id = 1;
    String err = '';
    for (final it in list) {
      // an alarm rings once and then snoozes itself: each follow-up is its own
      // scheduled notification, so it fires with the app closed
      final times = it.kind == 'alarm'
          ? repeatTimes(it.when, alarm.snoozeMinutes, alarm.repeats)
          : <DateTime>[it.when];
      try {
        for (var i = 0; i < times.length; i++) {
          final when = times[i];
          if (when.isBefore(now)) continue;
          final title = i == 0 ? it.title : '${it.title} (تذكير)';
          await NotificationService.schedule(
            id++,
            title,
            it.body,
            tz.TZDateTime.from(when, loc),
            it.kind,
            settings: alarm,
          );
        }
      } catch (e) {
        err = '$e';
        break;
      }
    }

    upcoming = list;
    if (err.isNotEmpty) {
      status = 'خطأ في الجدولة: $err';
    } else {
      status = 'تمت جدولة ${list.length} تنبيه';
      if (prayerEnabled && prayerCount == 0) {
        status += ' — تعذر تحميل مواقيت الصلاة (تأكد من الإنترنت)';
      }
      if (startDate == null) status += ' — حدّد بداية دورة الورديات من الإعدادات';
    }
    notifyListeners();
  }
}
