import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import 'models.dart';
import 'notifications.dart';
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
        final title = r.label.isEmpty ? (r.isZikr ? 'ذكر' : 'منبه') : r.label;
        final body = r.isZikr
            ? r.body
            : (st == null ? '' : 'وردية ${shiftNames[st]} ${shiftHours[st]}');
        items.add(Upcoming(when, title, r.isZikr ? 'zikr' : 'alarm', body));
      }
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
      try {
        await NotificationService.schedule(id++, it.title, it.body, it.when, it.kind);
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
