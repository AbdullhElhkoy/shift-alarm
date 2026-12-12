"""Patch the Android project `flutter create` generates, at build time.

The project keeps only its Dart sources in git; the workflow scaffolds Android,
copies the sources in, and runs this script. Everything Android-specific that
the app needs lives here, so every build is the same build.

Two things it fixes that the scaffold gets wrong for this app:

1. flutter_local_notifications needs exact alarms, the notification permission
   and the receivers that re-arm alarms after a reboot.
2. The release build must not shrink code. The plugin stores its scheduled
   payloads through Gson, and R8 strips the generic signatures Gson needs, so a
   minified release builds fine and then dies at runtime with
   "Missing type parameter" the moment you schedule an alarm. Minification is
   turned off for release, and proguard-rules.pro keeps the plugin and Gson even
   if somebody turns it back on.
"""

import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1]) / 'android' / 'app'

# ---- AndroidManifest ----
mf = root / 'src' / 'main' / 'AndroidManifest.xml'
t = mf.read_text(encoding='utf-8')
if 'SCHEDULE_EXACT_ALARM' not in t:
    perms = '''    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"/>
    <uses-permission android:name="android.permission.USE_EXACT_ALARM"/>
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
    <uses-permission android:name="android.permission.VIBRATE"/>
    <uses-permission android:name="android.permission.WAKE_LOCK"/>
    <uses-permission android:name="android.permission.USE_FULL_SCREEN_INTENT"/>
'''
    receivers = '''        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON"/>
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
'''
    t = t.replace('<application', perms + '    <application', 1)
    t = t.replace('</application>', receivers + '    </application>', 1)
    t = re.sub(r'android:label="[^"]*"', 'android:label="منبه الورديات"', t, count=1)
    mf.write_text(t, encoding='utf-8')

# ---- build.gradle (groovy) ----
g = root / 'build.gradle'
if not g.exists():
    sys.exit('build.gradle not found (expected Groovy gradle with Flutter 3.24.5)')
s = g.read_text(encoding='utf-8')

if 'coreLibraryDesugaringEnabled' not in s:
    if 'compileOptions {' not in s:
        sys.exit('compileOptions block not found')
    s = s.replace('compileOptions {', 'compileOptions {\n        coreLibraryDesugaringEnabled true', 1)
    s = s.replace('defaultConfig {', 'defaultConfig {\n        multiDexEnabled true', 1)
    s += "\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.0.4'\n}\n"

# release must not shrink: R8 eats the generic signatures Gson reads
if 'minifyEnabled false' not in s:
    match = re.search(r'release\s*\{', s)
    if match is None:
        sys.exit('release buildType not found in build.gradle')
    block = (
        '\n            // R8 strips the generics flutter_local_notifications hands to Gson,\n'
        '            // which turns zonedSchedule into a runtime "Missing type parameter".\n'
        '            minifyEnabled false\n'
        '            shrinkResources false\n'
        "            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'"
    )
    s = s[:match.end()] + block + s[match.end():]

g.write_text(s, encoding='utf-8')

# ---- hard override: nothing may turn shrinking back on for release ----
# The Flutter Gradle plugin configures the release build type too. Whatever it
# decides, the notification plugin needs its generic signatures at runtime, so
# this runs after the plugins have had their say.
if 'Nothing may turn shrinking back on' not in s:
    with g.open('a', encoding='utf-8') as f:
        f.write('''
// Nothing may turn shrinking back on for release: flutter_local_notifications
// hands Gson its payload types by reflection, and R8 strips the signatures.
// The scaffold's own buildTypes block cannot stop a plugin that sets this in
// afterEvaluate, so this runs after the plugins.
afterEvaluate {
    android.buildTypes.release.minifyEnabled = false
    android.buildTypes.release.shrinkResources = false
}
''')

# ---- proguard-rules.pro: the belt to the minifyEnabled braces ----
rules = root / 'proguard-rules.pro'
rules.write_text('''# Keep the notification plugin and Gson whole. R8 strips generic signatures by
# default; Gson needs them at runtime, and without them a scheduled alarm throws
# java.lang.RuntimeException: Missing type parameter.
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keep class com.google.gson.** { *; }
-keep class com.google.gson.reflect.TypeToken { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keepattributes EnclosingMethod
-keepattributes InnerClasses
-dontwarn com.google.gson.**
''', encoding='utf-8')


# ---- MainActivity: the phone's own ringtone picker, over a MethodChannel ----
# Android 8+ takes a notification channel's sound from a URI the *system* plays,
# so a chosen sound has to come from the system's ringtone list. That needs a
# few lines of Kotlin; the Dart side calls "shift_alarm/sounds".
main_activity = root / 'src' / 'main' / 'kotlin' / 'com' / 'abdullah' / 'shift_alarm' / 'MainActivity.kt'
if main_activity.exists() and 'shift_alarm/sounds' not in main_activity.read_text(encoding='utf-8'):
    main_activity.write_text("""package com.abdullah.shift_alarm

import android.content.Intent
import android.media.RingtoneManager
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The phone's ringtone picker, exposed to Dart.
 *
 * A notification channel's sound is a URI the system plays, so the only sounds
 * that genuinely work are the ones the system already knows: the ringtones in
 * RingtoneManager. The picker below returns one of those.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "shift_alarm/sounds"
    private val pickRequest = 4321
    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "defaultAlarmSound" ->
                        result.success(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)?.toString())
                    "pick" -> openPicker(call.argument<String>("current"), result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun openPicker(current: String?, result: MethodChannel.Result) {
        if (pendingResult != null) {
            result.error("busy", "the picker is already open", null)
            return
        }
        pendingResult = result
        val intent = Intent(RingtoneManager.ACTION_RINGTONE_PICKER).apply {
            putExtra(
                RingtoneManager.EXTRA_RINGTONE_TYPE,
                RingtoneManager.TYPE_ALARM or RingtoneManager.TYPE_RINGTONE
            )
            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
            putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "\u0627\u062e\u062a\u0631 \u0646\u063a\u0645\u0629 \u0627\u0644\u0645\u0646\u0628\u0647")
            if (current != null) {
                putExtra(RingtoneManager.EXTRA_RINGTONE_EXISTING_URI, Uri.parse(current))
            }
        }
        try {
            startActivityForResult(intent, pickRequest)
        } catch (e: Exception) {
            pendingResult = null
            result.error("no_picker", e.message, null)
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == pickRequest) {
            val uri = if (resultCode == RESULT_OK) {
                data?.getParcelableExtra<Uri>(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
            } else {
                null
            }
            pendingResult?.success(uri?.toString())
            pendingResult = null
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }
}
""", encoding='utf-8')

print('patched OK')
