#!/usr/bin/env python3
"""Manager tool: apply the Android setup (mobile/PLATFORM_SETUP.md) on top of a fresh `flutter create` project.
usage:  python tools/setup_android.py mobile          (run from the project root, AFTER `flutter create ... --platforms android .`)
Idempotent: running it twice changes nothing the second time. Every edit is anchored; if an anchor is missing
(a newer Flutter template) the script stops with a clear message instead of silently producing a broken project."""
import pathlib, re, sys

root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "mobile")
android = root / "android"
app = android / "app"
if not app.is_dir():
    sys.exit(f"{app} not found: run `flutter create --org com.yawmi --project-name yawmi --platforms android .` inside {root} first.")

changed = []


def read(p):
    return p.read_text(encoding="utf-8")


def write(p, text, what):
    p.write_text(text, encoding="utf-8")
    changed.append(what)


def need(cond, msg):
    if not cond:
        sys.exit("setup_android: " + msg)


# ---------------------------------------------------------------- AndroidManifest.xml
manifest_path = app / "src" / "main" / "AndroidManifest.xml"
m = read(manifest_path)
orig = m

PERMISSIONS = [
    "android.permission.INTERNET",
    "android.permission.ACCESS_FINE_LOCATION",
    "android.permission.ACCESS_COARSE_LOCATION",
    "android.permission.ACCESS_BACKGROUND_LOCATION",
    "android.permission.POST_NOTIFICATIONS",
    "android.permission.SCHEDULE_EXACT_ALARM",
    "android.permission.RECEIVE_BOOT_COMPLETED",
    "android.permission.VIBRATE",
    "android.permission.WAKE_LOCK",
    "android.permission.RECORD_AUDIO",
    "android.permission.ACTIVITY_RECOGNITION",
    "android.permission.health.READ_SLEEP",
]
need("<application" in m, "AndroidManifest.xml has no <application> element")
missing = [p for p in PERMISSIONS if f'android:name="{p}"' not in m]
if missing:
    block = "".join(f'    <uses-permission android:name="{p}" />\n' for p in missing)
    m = m.replace("    <application", block + "    <application", 1) if "    <application" in m else m.replace("<application", block + "<application", 1)

# main activity: single task (sharing intent) + share target + Health Connect rationale
need("<activity" in m and "</activity>" in m, "AndroidManifest.xml has no MainActivity <activity> block")
m = re.sub(r'android:launchMode="[A-Za-z]+"', 'android:launchMode="singleTask"', m, count=1)
if "android.intent.action.SEND" not in m:
    share = ('            <intent-filter>\n'
             '                <action android:name="android.intent.action.SEND" />\n'
             '                <category android:name="android.intent.category.DEFAULT" />\n'
             '                <data android:mimeType="text/plain" />\n'
             '            </intent-filter>\n')
    m = m.replace("        </activity>", share + "        </activity>", 1)
if "ACTION_SHOW_PERMISSIONS_RATIONALE" not in m:
    rationale = ('            <intent-filter>\n'
                 '                <action android:name="androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE" />\n'
                 '            </intent-filter>\n')
    m = m.replace("        </activity>", rationale + "        </activity>", 1)
if "ViewPermissionUsageActivity" not in m:
    alias = ('        <activity-alias\n'
             '            android:name="ViewPermissionUsageActivity"\n'
             '            android:exported="true"\n'
             '            android:targetActivity=".MainActivity"\n'
             '            android:permission="android.permission.START_VIEW_PERMISSION_USAGE">\n'
             '            <intent-filter>\n'
             '                <action android:name="android.intent.action.VIEW_PERMISSION_USAGE" />\n'
             '                <category android:name="android.intent.category.HEALTH_PERMISSIONS" />\n'
             '            </intent-filter>\n'
             '        </activity-alias>\n')
    m = m.replace("        </activity>\n", "        </activity>\n" + alias, 1)

# flutter_local_notifications receivers (scheduled notifications survive a reboot)
if "ScheduledNotificationReceiver" not in m:
    receivers = ('        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ActionBroadcastReceiver" />\n'
                 '        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />\n'
                 '        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">\n'
                 '            <intent-filter>\n'
                 '                <action android:name="android.intent.action.BOOT_COMPLETED" />\n'
                 '                <action android:name="android.intent.action.MY_PACKAGE_REPLACED" />\n'
                 '                <action android:name="android.intent.action.QUICKBOOT_POWERON" />\n'
                 '                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON" />\n'
                 '            </intent-filter>\n'
                 '        </receiver>\n')
    m = m.replace("    </application>", receivers + "    </application>", 1)

# queries: Health Connect + speech recognition
if "com.google.android.apps.healthdata" not in m or "android.speech.RecognitionService" not in m:
    extra = ""
    if "com.google.android.apps.healthdata" not in m:
        extra += '        <package android:name="com.google.android.apps.healthdata" />\n'
    if "android.speech.RecognitionService" not in m:
        extra += ('        <intent>\n            <action android:name="android.speech.RecognitionService" />\n        </intent>\n')
    if "<queries>" in m:
        m = m.replace("<queries>", "<queries>\n" + extra.rstrip("\n"), 1)
    else:
        m = m.replace("</manifest>", "    <queries>\n" + extra + "    </queries>\n</manifest>", 1)

if m != orig:
    write(manifest_path, m, "AndroidManifest.xml (permissions, share target, Health Connect, notification receivers, queries)")

# ---------------------------------------------------------------- MainActivity -> FlutterFragmentActivity (Health Connect permission launcher)
acts = list((app / "src" / "main").rglob("MainActivity.kt")) + list((app / "src" / "main").rglob("MainActivity.java"))
need(acts, "MainActivity.kt not found")
act = acts[0]
a = read(act)
if "FlutterFragmentActivity" not in a:
    if act.suffix == ".kt":
        a = a.replace("import io.flutter.embedding.android.FlutterActivity", "import io.flutter.embedding.android.FlutterFragmentActivity")
        a = a.replace(": FlutterActivity()", ": FlutterFragmentActivity()")
    else:
        a = a.replace("io.flutter.embedding.android.FlutterActivity", "io.flutter.embedding.android.FlutterFragmentActivity")
        a = a.replace("extends FlutterActivity", "extends FlutterFragmentActivity")
    need("FlutterFragmentActivity" in a, f"could not switch {act.name} to FlutterFragmentActivity")
    write(act, a, f"{act.name} -> FlutterFragmentActivity")

# ---------------------------------------------------------------- app/build.gradle(.kts): minSdk 26 (Health Connect) + core library desugaring
gradle = None
for name in ("build.gradle.kts", "build.gradle"):
    if (app / name).exists():
        gradle = app / name
        break
need(gradle is not None, "android/app/build.gradle(.kts) not found")
g = read(gradle)
kts = gradle.suffix == ".kts"
go = g

# minSdk
if kts:
    g = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 26", g)
    g = re.sub(r"minSdk\s*=\s*(\d+)", lambda x: "minSdk = 26" if int(x.group(1)) < 26 else x.group(0), g)
else:
    g = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 26", g)
    g = re.sub(r"minSdkVersion\s+(\d+)", lambda x: "minSdkVersion 26" if int(x.group(1)) < 26 else x.group(0), g)
need(re.search(r"minSdk(Version)?\s*=?\s*(2[6-9]|[3-9]\d)", g), "could not set minSdk to 26 in " + gradle.name)

# desugaring flag inside compileOptions
if "isCoreLibraryDesugaringEnabled" not in g and "coreLibraryDesugaringEnabled" not in g:
    if kts:
        need("compileOptions {" in g, "compileOptions block not found in " + gradle.name)
        g = g.replace("compileOptions {", "compileOptions {\n        isCoreLibraryDesugaringEnabled = true", 1)
    else:
        need("compileOptions {" in g, "compileOptions block not found in " + gradle.name)
        g = g.replace("compileOptions {", "compileOptions {\n        coreLibraryDesugaringEnabled true", 1)

# desugar_jdk_libs dependency
if "desugar_jdk_libs" not in g:
    dep = ('    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n' if kts
           else "    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n")
    if re.search(r"^dependencies\s*\{", g, re.M):
        g = re.sub(r"^dependencies\s*\{\n", lambda x: x.group(0) + dep, g, count=1, flags=re.M)
    else:
        g = g.rstrip("\n") + "\n\ndependencies {\n" + dep + "}\n"

if g != go:
    write(gradle, g, f"{gradle.name} (minSdk 26, core library desugaring)")

# ---------------------------------------------------------------- fixed signing key
# `flutter create` runs on a fresh CI machine, so the default debug key is NEW on every build and Android refuses to update the installed app
# (package conflicts with the existing package). When android/key.properties exists (the workflow writes it from the repository secrets) the
# debug signing config (also used by the release build type of the Flutter template) uses OUR key. Without it nothing changes.
KTS_SIGNING = """    signingConfigs {
        getByName("debug") {
            val keyProps = Properties()
            val keyFile = rootProject.file("key.properties")
            if (keyFile.exists()) {
                FileInputStream(keyFile).use { keyProps.load(it) }
                storeFile = rootProject.file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
            }
        }
    }
"""
# Imports are required: inside build.gradle.kts the bare name `java` is Gradle's Java extension, so `java.util.Properties` does not compile.
KTS_IMPORTS = "import java.io.FileInputStream\nimport java.util.Properties\n\n"
GROOVY_SIGNING = """    signingConfigs {
        debug {
            def keyProps = new Properties()
            def keyFile = rootProject.file("key.properties")
            if (keyFile.exists()) {
                keyFile.withInputStream { keyProps.load(it) }
                storeFile rootProject.file(keyProps['storeFile'])
                storePassword keyProps['storePassword']
                keyAlias keyProps['keyAlias']
                keyPassword keyProps['keyPassword']
            }
        }
    }
"""


def signing_patch(text, is_kts):
    if "key.properties" in text:
        return text
    add = KTS_SIGNING if is_kts else GROOVY_SIGNING
    patched = re.sub(r"^android\s*\{\n", lambda x: x.group(0) + add, text, count=1, flags=re.M)
    return KTS_IMPORTS + patched if is_kts and patched != text else patched


g2 = signing_patch(g, kts)
need("key.properties" in g2, "could not add the signing config (android block not found) in " + gradle.name)
if g2 != g:
    write(gradle, g2, f"{gradle.name} (fixed signing key from android/key.properties when present)")

# ---------------------------------------------------------------- gradle.properties: old plugins (e.g. receive_sharing_intent 1.8) compile Java 1.8 next to Kotlin 17;
# Gradle >= 8 turns that mismatch into an error. Downgrade it to a warning (the bytecode is compatible).
props = android / "gradle.properties"
pr = read(props) if props.exists() else ""
need_lines = ["kotlin.jvm.target.validation.mode=warning"]
missing_props = [l for l in need_lines if l.split("=")[0] not in pr]
if missing_props:
    if pr and not pr.endswith("\n"):
        pr += "\n"
    pr += "\n".join(missing_props) + "\n"
    write(props, pr, "gradle.properties (" + ", ".join(missing_props) + ")")

print("setup_android: " + ("changed:\n  - " + "\n  - ".join(changed) if changed else "nothing to change (already applied)"))
