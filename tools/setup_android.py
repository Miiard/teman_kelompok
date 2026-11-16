#!/usr/bin/env python3
"""Menyiapkan folder android/ (dan ios/) hasil `flutter create` agar Teman Kelompok jalan penuh.

Yang dilakukan (aman dijalankan berulang, file asli dicadangkan sebagai *.bak sekali):
  Android  - izin INTERNET, POST_NOTIFICATIONS, RECEIVE_BOOT_COMPLETED
           - receiver notifikasi terjadwal (flutter_local_notifications)
           - usesCleartextTraffic (http ke laptop saat uji; matikan dengan --cleartext off untuk rilis)
           - core library desugaring di build.gradle / build.gradle.kts
  iOS      - delegate notifikasi di AppDelegate.swift
           - NSAllowsLocalNetworking di Info.plist (http ke laptop satu WiFi), bila --cleartext on

Pemakaian (dari folder proyek Flutter, yang berisi pubspec.yaml):
    python3 tools/setup_android.py
    python3 tools/setup_android.py --cleartext off      # build rilis dengan HTTPS
"""
import argparse, os, re, shutil, sys

DESUGAR = 'com.android.tools:desugar_jdk_libs:2.1.4'
PERMS = [
    'android.permission.INTERNET',
    'android.permission.POST_NOTIFICATIONS',
    'android.permission.RECEIVE_BOOT_COMPLETED',
]
RECEIVERS = '''
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
'''
changes = []


def read(p):
    with open(p, encoding='utf-8') as f:
        return f.read()


def write(p, s):
    if not os.path.exists(p + '.bak'):
        shutil.copy(p, p + '.bak')
    with open(p, 'w', encoding='utf-8', newline='') as f:
        f.write(s)


def patch_manifest(p, cleartext):
    s = read(p)
    o = s
    add = ''.join(f'    <uses-permission android:name="{x}"/>\n' for x in PERMS if x not in s)
    if add:
        s = re.sub(r'(\n[ \t]*)(<application\b)', lambda m: '\n' + add.rstrip('\n') + m.group(1) + m.group(2), s, count=1)
    if 'ScheduledNotificationReceiver' not in s:
        s = s.replace('</application>', RECEIVERS.rstrip(' ') + '    </application>', 1)
    has = re.search(r'android:usesCleartextTraffic="(true|false)"', s)
    want = 'true' if cleartext else 'false'
    if has:
        s = s.replace(has.group(0), f'android:usesCleartextTraffic="{want}"')
    else:
        s = re.sub(r'<application\b', f'<application\n        android:usesCleartextTraffic="{want}"', s, count=1)
    if s != o:
        write(p, s)
        changes.append(f'{p}: izin, receiver notifikasi, cleartext={want}')


def patch_gradle(p):
    s = read(p)
    o = s
    kts = p.endswith('.kts')
    flag = 'isCoreLibraryDesugaringEnabled = true' if kts else 'coreLibraryDesugaringEnabled true'
    dep = f'coreLibraryDesugaring("{DESUGAR}")' if kts else f"coreLibraryDesugaring '{DESUGAR}'"
    if 'oreLibraryDesugaringEnabled' not in s:
        if re.search(r'compileOptions\s*\{', s):
            s = re.sub(r'(compileOptions\s*\{)', r'\1\n        ' + flag, s, count=1)
        else:
            s = re.sub(r'(\n\s*android\s*\{)', r'\1\n    compileOptions {\n        ' + flag + '\n    }\n', s, count=1)
    if 'desugar_jdk_libs' not in s:
        if re.search(r'\ndependencies\s*\{', s):
            s = re.sub(r'(\ndependencies\s*\{)', r'\1\n    ' + dep, s, count=1)
        else:
            s = s.rstrip('\n') + '\n\ndependencies {\n    ' + dep + '\n}\n'
    if s != o:
        write(p, s)
        changes.append(f'{p}: core library desugaring')


def patch_appdelegate(p):
    s = read(p)
    if 'UNUserNotificationCenter' in s:
        return
    line = ('    if #available(iOS 10.0, *) {\n'
            '      UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate\n'
            '    }\n')
    n = re.sub(r'(\n[ \t]*GeneratedPluginRegistrant\.register\(with: self\))', '\n' + line.rstrip('\n') + r'\1', s, count=1)
    if n != s:
        write(p, n)
        changes.append(f'{p}: delegate notifikasi iOS')


def patch_plist(p):
    s = read(p)
    if 'NSAppTransportSecurity' in s:
        return
    block = ('\t<key>NSAppTransportSecurity</key>\n\t<dict>\n\t\t<key>NSAllowsLocalNetworking</key>\n'
             '\t\t<true/>\n\t</dict>\n')
    n = s.replace('</dict>\n</plist>', block + '</dict>\n</plist>', 1)
    if n != s:
        write(p, n)
        changes.append(f'{p}: NSAllowsLocalNetworking')


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--project', default='.', help='folder proyek Flutter (berisi pubspec.yaml)')
    ap.add_argument('--cleartext', choices=['on', 'off'], default='on',
                    help='izinkan http (uji ke laptop). Pakai off untuk rilis dengan HTTPS.')
    a = ap.parse_args()
    root = a.project
    if not os.path.exists(os.path.join(root, 'pubspec.yaml')):
        sys.exit('pubspec.yaml tidak ditemukan. Jalankan dari folder proyek Flutter atau pakai --project.')
    man = os.path.join(root, 'android', 'app', 'src', 'main', 'AndroidManifest.xml')
    if not os.path.exists(man):
        sys.exit('Folder android/ belum ada. Jalankan dulu:  flutter create --platforms=android,ios .')
    patch_manifest(man, a.cleartext == 'on')
    for g in ('build.gradle.kts', 'build.gradle'):
        gp = os.path.join(root, 'android', 'app', g)
        if os.path.exists(gp):
            patch_gradle(gp)
            break
    else:
        print('PERINGATAN: android/app/build.gradle(.kts) tidak ditemukan, desugaring dilewati.')
    ad = os.path.join(root, 'ios', 'Runner', 'AppDelegate.swift')
    if os.path.exists(ad):
        patch_appdelegate(ad)
    pl = os.path.join(root, 'ios', 'Runner', 'Info.plist')
    if os.path.exists(pl) and a.cleartext == 'on':
        patch_plist(pl)
    print('\n'.join('✓ ' + c for c in changes) if changes else 'Sudah lengkap, tidak ada yang diubah.')


if __name__ == '__main__':
    main()
