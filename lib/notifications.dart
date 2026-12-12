import 'dart:typed_data';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  static Future<void> init() async {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(settings);
  }

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  static Future<void> requestPermissions() async {
    await _android?.requestNotificationsPermission();
    await _android?.requestExactAlarmsPermission();
  }

  static Future<void> cancelAll() => _plugin.cancelAll();

  static NotificationDetails _details(String kind, String body) {
    final isAlarm = kind == 'alarm';
    final channelId = isAlarm ? 'shift_alarms' : (kind == 'prayer' ? 'prayers' : 'azkar');
    final channelName = isAlarm ? 'منبهات الورديات' : (kind == 'prayer' ? 'مواقيت الصلاة' : 'الأذكار');
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        category: isAlarm ? AndroidNotificationCategory.alarm : AndroidNotificationCategory.reminder,
        fullScreenIntent: isAlarm,
        audioAttributesUsage: isAlarm ? AudioAttributesUsage.alarm : AudioAttributesUsage.notification,
        additionalFlags: isAlarm ? Int32List.fromList(<int>[4]) : null,
        styleInformation: BigTextStyleInformation(body),
      ),
    );
  }

  static Future<void> schedule(int id, String title, String body, tz.TZDateTime when, String kind) {
    return _plugin.zonedSchedule(
      id,
      title,
      body,
      when,
      _details(kind, body),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  static Future<void> test() {
    return schedule(
      9999,
      'اختبار المنبه',
      'لو سمعت الصوت يبقى كل حاجة تمام',
      tz.TZDateTime.now(tz.local).add(const Duration(seconds: 10)),
      'alarm',
    );
  }
}
