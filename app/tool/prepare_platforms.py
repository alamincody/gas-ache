#!/usr/bin/env python3
"""Applies Gas Ache?'s native setup on top of the folders `flutter create` makes.

Run from the app folder after:
    flutter create --org com.gasache --project-name gas_ache --platforms android,ios .

Safe to run any number of times: every change checks whether it is already done.
Works on Windows, macOS and Linux (Python 3.8+).
"""
from __future__ import annotations

import plistlib
import re
import shutil
import sys
from pathlib import Path

APP = Path(__file__).resolve().parent.parent
NATIVE = APP / "tool" / "native"
APP_ID = "com.gasache.app"
IOS_MIN = "15.0"
ANDROID_MIN_SDK = 24
GOOGLE_SERVICES_VERSION = "4.4.2"
TEST_ADMOB_ANDROID = "ca-app-pub-3940256099942544~3347511713"
TEST_ADMOB_IOS = "ca-app-pub-3940256099942544~1458002511"


def fail(msg: str) -> None:
    print(f"prepare_platforms: {msg}", file=sys.stderr)
    sys.exit(1)


def read(p: Path) -> str:
    return p.read_text(encoding="utf-8")


def write(p: Path, text: str) -> None:
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(text, encoding="utf-8", newline="\n")


def sub_once(text: str, pattern: str, repl: str, what: str, flags: int = 0) -> str:
    new, n = re.subn(pattern, repl, text, count=1, flags=flags)
    if n == 0:
        fail(f"could not find {what}; the Flutter template may have changed")
    return new


# --------------------------------------------------------------------------- Android

def android() -> None:
    root = APP / "android"
    if not root.exists():
        fail("android/ is missing. Run `flutter create` first (see the docstring).")
    app_dir = root / "app"
    gradle = app_dir / "build.gradle.kts"
    if not gradle.exists():
        fail("android/app/build.gradle.kts not found (Groovy build files are not supported)")

    # Kotlin sources: drop the generated MainActivity, install ours.
    kotlin_root = app_dir / "src" / "main" / "kotlin"
    for old in kotlin_root.rglob("MainActivity.kt"):
        if old.parent != kotlin_root / "com" / "gasache" / "app":
            old.unlink()
    for empty in sorted(kotlin_root.rglob("*"), reverse=True):
        if empty.is_dir() and not any(empty.iterdir()):
            empty.rmdir()
    target_pkg = kotlin_root / "com" / "gasache" / "app"
    for src in (NATIVE / "android" / "kotlin").glob("*.kt"):
        write(target_pkg / src.name, read(src))

    # Resources (widget layout, drawables, strings, colours).
    res_src = NATIVE / "android" / "res"
    for src in res_src.rglob("*"):
        if src.is_file():
            dest = app_dir / "src" / "main" / "res" / src.relative_to(res_src)
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(src, dest)

    # build.gradle.kts
    g = read(gradle)
    g = re.sub(r'namespace\s*=\s*"[^"]+"', f'namespace = "{APP_ID}"', g, count=1)
    g = re.sub(r'applicationId\s*=\s*"[^"]+"', f'applicationId = "{APP_ID}"', g, count=1)
    if "maxOf(" not in g:
        g = sub_once(g, r"minSdk\s*=\s*flutter\.minSdkVersion", f"minSdk = maxOf({ANDROID_MIN_SDK}, flutter.minSdkVersion)", "minSdk")
    if "admobAppId" not in g:
        g = sub_once(
            g,
            r"(versionName\s*=\s*flutter\.versionName)",
            r'\1\n        manifestPlaceholders["admobAppId"] =\n'
            r'            (project.findProperty("ADMOB_APP_ID_ANDROID") as String?)\n'
            f'                ?: "{TEST_ADMOB_ANDROID}"',
            "versionName",
        )
    if 'create("release")' not in g:
        g = sub_once(
            g,
            r"(\n\s*buildTypes\s*\{)",
            "\n    signingConfigs {\n"
            '        create("release") {\n'
            '            val keyFile = rootProject.file("key.properties")\n'
            "            if (keyFile.exists()) {\n"
            "                val props = Properties()\n"
            "                keyFile.inputStream().use { props.load(it) }\n"
            '                storeFile = file(props.getProperty("storeFile"))\n'
            '                storePassword = props.getProperty("storePassword")\n'
            '                keyAlias = props.getProperty("keyAlias")\n'
            '                keyPassword = props.getProperty("keyPassword")\n'
            "            }\n"
            "        }\n"
            "    }\n"
            r"\1",
            "buildTypes",
        )
        g = sub_once(
            g,
            r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)',
            'signingConfig = if (rootProject.file("key.properties").exists()) {\n'
            '                signingConfigs.getByName("release")\n'
            "            } else {\n"
            '                signingConfigs.getByName("debug")\n'
            "            }",
            "release signingConfig",
        )
    # Google services (only when google-services.json has been added).
    has_gs = (app_dir / "google-services.json").exists()
    if has_gs and "com.google.gms.google-services" not in g:
        g = sub_once(g, r"(plugins\s*\{)", r'\1\n    id("com.google.gms.google-services")', "plugins block")
    if not has_gs:
        # Without the json the plugin fails the build, so keep it off.
        g = re.sub(r'\n\s*id\("com\.google\.gms\.google-services"\)[^\n]*', "", g)
    g = g.replace("java.util.Properties()", "Properties()")
    if "import java.util.Properties" not in g:
        g = "import java.util.Properties\n\n" + g
    write(gradle, g)

    settings = root / "settings.gradle.kts"
    if not has_gs and settings.exists():
        write(settings, re.sub(r'\n\s*id\("com\.google\.gms\.google-services"\)[^\n]*', "", read(settings)))
    if has_gs and settings.exists():
        s = read(settings)
        if "com.google.gms.google-services" not in s:
            s = sub_once(
                s,
                r'(id\("com\.android\.application"\)[^\n]*\n)',
                rf'\1    id("com.google.gms.google-services") version "{GOOGLE_SERVICES_VERSION}" apply false\n',
                "android application plugin in settings.gradle.kts",
            )
            write(settings, s)

    # AndroidManifest.xml
    manifest = app_dir / "src" / "main" / "AndroidManifest.xml"
    m = read(manifest)
    if 'xmlns:tools=' not in m:
        m = sub_once(m, r"<manifest\s", '<manifest xmlns:tools="http://schemas.android.com/tools" ', "manifest tag")
    for perm in ("android.permission.INTERNET", "android.permission.POST_NOTIFICATIONS"):
        if perm not in m:
            m = sub_once(m, r"(\s*<application)", f'\n    <uses-permission android:name="{perm}" />\\1', "application tag")
    m = re.sub(r'android:label="[^"]*"', 'android:label="@string/app_name"', m, count=1)
    if "android:allowBackup" not in m:
        m = sub_once(m, r"<application\b", '<application\n        android:allowBackup="false"\n        android:fullBackupContent="false"\n        android:dataExtractionRules="@xml/data_extraction_rules"', "application tag")
    if "GasWidgetProvider" not in m:
        block = f"""
        <meta-data
            android:name="com.google.android.gms.ads.APPLICATION_ID"
            android:value="${{admobAppId}}" />
        <meta-data
            android:name="com.google.firebase.messaging.default_notification_channel_id"
            android:value="gas_alerts" />
        <meta-data
            android:name="com.google.firebase.messaging.default_notification_icon"
            android:resource="@drawable/ic_notification" />
        <meta-data
            android:name="com.google.firebase.messaging.default_notification_color"
            android:resource="@color/flame" />

        <receiver
            android:name=".GasWidgetProvider"
            android:exported="false">
            <intent-filter>
                <action android:name="android.appwidget.action.APPWIDGET_UPDATE" />
            </intent-filter>
            <meta-data
                android:name="android.appwidget.provider"
                android:resource="@xml/gas_widget_info" />
        </receiver>

        <!-- Not exported: only this app's own widget can trigger reports. -->
        <receiver
            android:name="es.antonborri.home_widget.HomeWidgetBackgroundReceiver"
            android:exported="false"
            tools:replace="android:exported" />
"""
        m = sub_once(m, r"(\s*</application>)", block.rstrip() + r"\1", "</application>")
    write(manifest, m)

    # Backups off: the anonymous sign-in token should not move to other devices.
    write(
        app_dir / "src" / "main" / "res" / "xml" / "data_extraction_rules.xml",
        """<?xml version="1.0" encoding="utf-8"?>
<data-extraction-rules>
    <cloud-backup>
        <exclude domain="root" />
        <exclude domain="sharedpref" />
        <exclude domain="database" />
        <exclude domain="file" />
    </cloud-backup>
    <device-transfer>
        <exclude domain="root" />
        <exclude domain="sharedpref" />
        <exclude domain="database" />
        <exclude domain="file" />
    </device-transfer>
</data-extraction-rules>
""",
    )

    # Never commit signing secrets.
    gi = root / ".gitignore"
    text = read(gi) if gi.exists() else ""
    for line in ("key.properties", "*.jks", "*.keystore", "upload-keystore*"):
        if line not in text.splitlines():
            text += ("" if text.endswith("\n") or not text else "\n") + line + "\n"
    write(gi, text)
    print("Android: done")


# --------------------------------------------------------------------------- iOS

PODFILE = """# Generated by tool/prepare_platforms.py
platform :ios, '{min}'

# CocoaPods analytics sends network stats synchronously affecting flutter build latency.
ENV['COCOAPODS_DISABLE_STATS'] = 'true'

project 'Runner', {{
  'Debug' => :debug,
  'Profile' => :release,
  'Release' => :release,
}}

def flutter_root
  generated_xcode_build_settings_path = File.expand_path(File.join('..', 'Flutter', 'Generated.xcconfig'), __FILE__)
  unless File.exist?(generated_xcode_build_settings_path)
    raise "#{{generated_xcode_build_settings_path}} must exist. If you're running pod install manually, make sure flutter pub get is executed first"
  end

  File.foreach(generated_xcode_build_settings_path) do |line|
    matches = line.match(/FLUTTER_ROOT\\=(.*)/)
    return matches[1].strip if matches
  end
  raise "FLUTTER_ROOT not found in #{{generated_xcode_build_settings_path}}. Try deleting Generated.xcconfig, then run flutter pub get"
end

require File.expand_path(File.join('packages', 'flutter_tools', 'bin', 'podhelper'), flutter_root)

flutter_ios_podfile_setup

target 'Runner' do
  use_frameworks!

  flutter_install_all_ios_pods File.dirname(File.realpath(__FILE__))
  target 'RunnerTests' do
    inherit! :search_paths
  end
end

post_install do |installer|
  installer.pods_project.targets.each do |target|
    flutter_additional_ios_build_settings(target)
    target.build_configurations.each do |config|
      config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '{min}'
    end
  end
end
"""


def ios() -> None:
    root = APP / "ios"
    if not root.exists():
        fail("ios/ is missing. Run `flutter create` first.")

    # Info.plist
    plist_path = root / "Runner" / "Info.plist"
    with plist_path.open("rb") as f:
        info = plistlib.load(f)
    info["CFBundleDisplayName"] = "Gas Ache?"
    info["CFBundleName"] = "Gas Ache?"
    info["CFBundleDevelopmentRegion"] = "bn"
    info["CFBundleLocalizations"] = ["bn", "en"]
    info["GADApplicationIdentifier"] = info.get("GADApplicationIdentifier") or TEST_ADMOB_IOS
    info["SKAdNetworkItems"] = [{"SKAdNetworkIdentifier": "cstr6suwn9.skadnetwork"}]
    modes = set(info.get("UIBackgroundModes", []))
    modes.update({"remote-notification", "fetch"})
    info["UIBackgroundModes"] = sorted(modes)
    info["ITSAppUsesNonExemptEncryption"] = False  # only standard HTTPS
    info["LSApplicationQueriesSchemes"] = ["https", "mailto", "tel"]
    with plist_path.open("wb") as f:
        plistlib.dump(info, f)

    # Push entitlement.
    write(
        root / "Runner" / "Runner.entitlements",
        """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>aps-environment</key>
	<string>development</string>
</dict>
</plist>
""",
    )

    # Xcode project: bundle id, minimum iOS, entitlements.
    pbx = root / "Runner.xcodeproj" / "project.pbxproj"
    p = read(pbx)
    p = re.sub(r"PRODUCT_BUNDLE_IDENTIFIER = [^;]*\.RunnerTests;", f"PRODUCT_BUNDLE_IDENTIFIER = {APP_ID}.RunnerTests;", p)
    p = re.sub(r"PRODUCT_BUNDLE_IDENTIFIER = (?![^;]*RunnerTests)[^;]+;", f"PRODUCT_BUNDLE_IDENTIFIER = {APP_ID};", p)
    p = re.sub(r"IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;", f"IPHONEOS_DEPLOYMENT_TARGET = {IOS_MIN};", p)
    if "CODE_SIGN_ENTITLEMENTS" not in p:
        p, n = re.subn(
            r"(\n(\s*)ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;)",
            r"\1\n\2CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;",
            p,
        )
        if n == 0:
            fail("could not add CODE_SIGN_ENTITLEMENTS to project.pbxproj")
    write(pbx, p)

    podfile = root / "Podfile"
    if not podfile.exists():
        write(podfile, PODFILE.format(min=IOS_MIN))
    else:
        pf = read(podfile)
        pf = re.sub(r"^#?\s*platform :ios, '[0-9.]+'", f"platform :ios, '{IOS_MIN}'", pf, count=1, flags=re.M)
        write(podfile, pf)
    print("iOS: done")


if __name__ == "__main__":
    android()
    ios()
