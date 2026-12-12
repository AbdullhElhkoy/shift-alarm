import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import 'models.dart';

class PrayerService {
  static DateTime? _lastFail;

  static Future<List<dynamic>?> _month(int y, int m, City c) async {
    final sp = await SharedPreferences.getInstance();
    final key = 'pt_${y}_${m}_${c.lat}_${c.lng}';
    final cached = sp.getString(key);
    if (cached != null) return jsonDecode(cached) as List<dynamic>;
    if (_lastFail != null && DateTime.now().difference(_lastFail!) < const Duration(minutes: 2)) {
      return null;
    }
    try {
      final uri = Uri.parse(
          'https://api.aladhan.com/v1/calendar/$y/$m?latitude=${c.lat}&longitude=${c.lng}&method=5&timezonestring=Africa/Cairo');
      final res = await http.get(uri).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final data = (jsonDecode(res.body) as Map<String, dynamic>)['data'] as List<dynamic>;
        final out = data.map((e) {
          final t = (e as Map<String, dynamic>)['timings'] as Map<String, dynamic>;
          return <String, String>{for (final k in prayerKeys) k: (t[k] as String).substring(0, 5)};
        }).toList();
        await sp.setString(key, jsonEncode(out));
        return out;
      }
    } catch (_) {}
    _lastFail = DateTime.now();
    return null;
  }

  static Future<tz.TZDateTime?> time(DateTime d, String key, City c) async {
    final list = await _month(d.year, d.month, c);
    if (list == null || d.day > list.length) return null;
    final s = (list[d.day - 1] as Map<String, dynamic>)[key] as String;
    final hm = s.split(':');
    return tz.TZDateTime(tz.local, d.year, d.month, d.day, int.parse(hm[0]), int.parse(hm[1]));
  }

  static Future<void> clearCache() async {
    final sp = await SharedPreferences.getInstance();
    for (final k in sp.getKeys().where((k) => k.startsWith('pt_')).toList()) {
      await sp.remove(k);
    }
    _lastFail = null;
  }
}
