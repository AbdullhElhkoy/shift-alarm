import 'package:flutter/material.dart';

const shiftNames = ['صباحية', 'مسائية', 'ليلية', 'إجازة'];
const shiftHours = ['8ص - 4م', '4م - 12 منتصف الليل', '12 منتصف الليل - 8ص', 'راحة'];
const shiftStart = [480, 960, 0, 0]; // دقائق من منتصف الليل
const shiftEnd = [960, 1440, 480, 0];
const shiftColors = [Color(0xFFFFB300), Color(0xFFE64A19), Color(0xFF3949AB), Color(0xFF43A047)];

const monthNames = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'
];
const weekdayNames = ['الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
const weekdayShort = ['سبت', 'أحد', 'إثن', 'ثلا', 'أرب', 'خمي', 'جمع'];

const prayerKeys = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
const prayerAr = ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'];

class City {
  final String name;
  final double lat;
  final double lng;
  const City(this.name, this.lat, this.lng);
}

const cities = [
  City('القاهرة', 30.0444, 31.2357),
  City('مدينة السادات', 30.3647, 30.5442),
  City('الإسكندرية', 31.2001, 29.9187),
  City('الجيزة', 30.0131, 31.2089),
  City('المنصورة', 31.0409, 31.3785),
  City('أسيوط', 27.1809, 31.1837),
];

String fmtTime(int h, int m) {
  final p = h < 12 ? 'ص' : 'م';
  var hh = h % 12;
  if (hh == 0) hh = 12;
  return '$hh:${m.toString().padLeft(2, '0')} $p';
}

String fmtDuration(int mins) {
  final h = mins ~/ 60;
  final m = mins % 60;
  final parts = <String>[];
  if (h > 0) parts.add(h == 1 ? 'ساعة' : (h == 2 ? 'ساعتين' : '$h ساعات'));
  if (m > 0) parts.add('$m دقيقة');
  return parts.join(' و ');
}

class Rule {
  int uid;
  String label;
  bool enabled;
  bool isZikr;
  String body;
  bool relative; // true: نسبي للوردية، false: وقت ثابت
  bool fromStart; // نسبةً لبداية أو نهاية الوردية
  int offset; // بالدقائق، سالب = قبل
  int hour;
  int minute;
  List<int> shifts; // 0 صباحي، 1 مسائي، 2 ليلي، 3 إجازة

  Rule({
    required this.uid,
    this.label = '',
    this.enabled = true,
    this.isZikr = false,
    this.body = '',
    this.relative = true,
    this.fromStart = true,
    this.offset = -60,
    this.hour = 9,
    this.minute = 0,
    List<int>? shifts,
  }) : shifts = shifts ?? [0, 1, 2];

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'label': label,
        'enabled': enabled,
        'isZikr': isZikr,
        'body': body,
        'relative': relative,
        'fromStart': fromStart,
        'offset': offset,
        'hour': hour,
        'minute': minute,
        'shifts': shifts,
      };

  factory Rule.fromJson(Map<String, dynamic> j) => Rule(
        uid: j['uid'] as int,
        label: j['label'] as String,
        enabled: j['enabled'] as bool,
        isZikr: j['isZikr'] as bool,
        body: j['body'] as String,
        relative: j['relative'] as bool,
        fromStart: j['fromStart'] as bool,
        offset: j['offset'] as int,
        hour: j['hour'] as int,
        minute: j['minute'] as int,
        shifts: (j['shifts'] as List).map((e) => e as int).toList(),
      );

  String describe() {
    final where = shifts.length >= 4 ? 'كل الأيام' : shifts.map((i) => shiftNames[i]).join(' + ');
    if (!relative) return '${fmtTime(hour, minute)} • $where';
    final anchor = fromStart ? 'بداية' : 'نهاية';
    if (offset == 0) return 'عند $anchor الوردية • $where';
    final dir = offset < 0 ? 'قبل' : 'بعد';
    return '${fmtDuration(offset.abs())} $dir $anchor الوردية • $where';
  }
}
