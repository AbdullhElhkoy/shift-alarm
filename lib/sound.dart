import 'dart:io';

import 'package:flutter/services.dart';

/// Picking an alarm sound from the phone.
///
/// Android only, and deliberately narrow: the system's own ringtone picker
/// returns a URI the system can play, which is what a notification channel
/// needs. Arbitrary audio files are not usable here - a channel's sound is a
/// URI the *system* plays, and a file picked from storage has no lasting grant
/// for that. The Kotlin side lives in MainActivity (see tool/patch_android.py).
class SoundPicker {
  static const MethodChannel _channel = MethodChannel('shift_alarm/sounds');

  static bool get isSupported => Platform.isAndroid;

  /// Opens the phone's ringtone picker. Returns the chosen sound URI, or null
  /// when the user backs out.
  static Future<String?> pick({String? current}) async {
    if (!isSupported) return null;
    try {
      return await _channel.invokeMethod<String>('pick', {'current': current});
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// The phone's current alarm sound, offered as a starting point.
  static Future<String?> defaultAlarmSound() async {
    if (!isSupported) return null;
    try {
      return await _channel.invokeMethod<String>('defaultAlarmSound');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
