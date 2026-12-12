import 'dart:typed_data';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'features.dart';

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

  /// A short, stable tag for a sound URI, so one sound gets one channel.
  ///
  /// Android fixes a channel's sound when the channel is created and ignores
  /// later changes, so a different sound has to be a different channel.
  static String soundTag(String uri) {
    var hash = 0;
    for (final unit in uri.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash.toRadixString(16);
  }

  static String channelId(String kind, AlarmSettings settings) {
    switch (kind) {
      case 'alarm':
        final uri = settings.soundUri;
        return uri == null ? 'shift_alarms' : 'shift_alarms_${soundTag(uri)}';
      case 'prayer':
        return 'prayers';
      case 'reminder':
        return 'reminders';
      default:
        return 'azkar';
    }
  }

  static NotificationDetails _details(String kind, String body, AlarmSettings settings) {
    final isAlarm = kind == 'alarm';
    final isReminder = kind == 'reminder';
    final channelId = NotificationService.channelId(kind, settings);
    final channelName = isAlarm
        ? (settings.soundUri == null
            ? 'منبهات الورديات'
            : 'منبهات الورديات (نغمة مختارة)')
        : (kind == 'prayer'
            ? 'مواقيت الصلاة'
            : (isReminder ? 'تذكيرات' : 'الأذكار'));

    AndroidNotificationSound? sound;
    if (isAlarm && settings.soundUri != null) {
      // a sound chosen from the phone: its own channel, because Android binds a
      // channel's sound at creation and ignores later changes
      sound = UriAndroidNotificationSound(settings.soundUri!);
    }

    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        importance: isReminder ? Importance.high : Importance.max,
        priority: isReminder ? Priority.high : Priority.max,
        playSound: true,
        enableVibration: true,
        sound: sound,
        category: isAlarm
            ? AndroidNotificationCategory.alarm
            : (isReminder ? AndroidNotificationCategory.reminder : AndroidNotificationCategory.reminder),
        fullScreenIntent: isAlarm,
        audioAttributesUsage:
            isAlarm ? AudioAttributesUsage.alarm : AudioAttributesUsage.notification,
        additionalFlags: isAlarm ? Int32List.fromList(<int>[4]) : null,
        styleInformation: BigTextStyleInformation(body),
      ),
    );
  }

  static Future<void> schedule(
    int id,
    String title,
    String body,
    tz.TZDateTime when,
    String kind, {
    AlarmSettings? settings,
  }) {
    final alarm = settings ?? AlarmSettings();
    return _plugin.zonedSchedule(
      id,
      title,
      body,
      when,
      _details(kind, body, alarm),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  static Future<void> test({AlarmSettings? settings}) {
    return schedule(
      9999,
      'اختبار المنبه',
      'لو سمعت الصوت يبقى كل حاجة تمام',
      tz.TZDateTime.now(tz.local).add(const Duration(seconds: 10)),
      'alarm',
      settings: settings,
    );
  }
}
