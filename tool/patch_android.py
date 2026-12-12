import sys, pathlib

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
    import re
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
    g.write_text(s, encoding='utf-8')
print('patched OK')
