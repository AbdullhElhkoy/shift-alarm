import 'package:flutter_test/flutter_test.dart';
import 'package:shift_alarm/features.dart';
import 'package:shift_alarm/notifications.dart';

/// A chosen sound has to get its own notification channel: Android fixes a
/// channel's sound when the channel is created and ignores later changes.
void main() {
  test('the default alarm channel is the one the app always used', () {
    expect(NotificationService.channelId('alarm', AlarmSettings()), 'shift_alarms');
  });

  test('a chosen sound gets a channel of its own', () {
    final settings = AlarmSettings(soundUri: 'content://media/internal/audio/media/42');
    final id = NotificationService.channelId('alarm', settings);
    expect(id, isNot('shift_alarms'));
    expect(id.startsWith('shift_alarms_'), isTrue);
  });

  test('the same sound always lands on the same channel', () {
    final a = AlarmSettings(soundUri: 'content://media/internal/audio/media/42');
    final b = AlarmSettings(soundUri: 'content://media/internal/audio/media/42');
    expect(NotificationService.channelId('alarm', a), NotificationService.channelId('alarm', b));
  });

  test('two different sounds never share a channel', () {
    final a = AlarmSettings(soundUri: 'content://media/internal/audio/media/42');
    final b = AlarmSettings(soundUri: 'content://media/internal/audio/media/77');
    expect(NotificationService.channelId('alarm', a),
        isNot(NotificationService.channelId('alarm', b)));
  });

  test('reminders and prayers keep their own channels', () {
    expect(NotificationService.channelId('reminder', AlarmSettings()), 'reminders');
    expect(NotificationService.channelId('prayer', AlarmSettings()), 'prayers');
    expect(NotificationService.channelId('zikr', AlarmSettings()), 'azkar');
  });
}
