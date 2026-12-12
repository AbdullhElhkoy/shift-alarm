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

print('patched OK')
