#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Essaie Color dans des émulateurs d'Android sans fenêtre, sur une machine
Linux de GitHub (flux « Android ») : un téléphone, puis une tablette.

    essayer-dans-l-emulateur.py COLOR-ESSAI.apk COLOR.apk DOSSIER_DU_RAPPORT

La première application est construite avec COLOR_SELF_TEST : au lancement elle
essaie sur l'appareil ce qu'aucun autre essai ne voit (lib/device_self_test
.dart) et l'écrit dans son dossier. La seconde est celle de tout le monde :
elle doit s'ouvrir, et l'image de son écran est gardée. Sur le Mac du projet,
« Essayer Color sur Android » fait la même chose dans une fenêtre."""
import json
import os
from pathlib import Path
import subprocess
import sys
import time

IMAGE = 'system-images;android-36;google_apis;x86_64'
DEVICES = [('telephone', 'pixel_7', 5554), ('tablette', 'pixel_tablet', 5556)]
BUNDLE_ID = 'fr.aisml.color'
SDK = Path(os.environ['ANDROID_HOME'])
ADB = SDK / 'platform-tools' / 'adb'
# The two tools do not look for the emulators in the same place by themselves.
os.environ['ANDROID_AVD_HOME'] = str(Path(os.environ.get('RUNNER_TEMP', '/tmp')) / 'emulateurs')
PNG_SIGNATURE = b'\x89PNG\r\n\x1a\n'


def said(command, timeout=120):
    """What a command answers: its code and its two outputs together."""
    try:
        done = subprocess.run([str(part) for part in command], stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, timeout=timeout)
    except subprocess.TimeoutExpired:
        return 124, ''
    return done.returncode, done.stdout.decode('utf-8', 'replace')


def must(command, timeout=300):
    code, text = said(command, timeout)
    if code != 0:
        sys.exit('%s : code %d\n%s' % (' '.join(map(str, command)), code, text[-3000:]))
    return text


def started(name, model, port, report):
    """A new emulator, without a window, ready to be used."""
    Path(os.environ['ANDROID_AVD_HOME']).mkdir(parents=True, exist_ok=True)
    manager = SDK / 'cmdline-tools' / 'latest' / 'bin' / 'avdmanager'
    done = subprocess.run([str(manager), 'create', 'avd', '--force', '-n', name, '-k', IMAGE,
                           '-d', model], input='no\n', universal_newlines=True,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if done.returncode != 0:
        sys.exit('émulateur « %s » : %s' % (name, done.stdout[-2000:]))
    log = (report / ('emulateur-%s.log' % name)).open('w')
    process = subprocess.Popen(
        [str(SDK / 'emulator' / 'emulator'), '-avd', name, '-port', str(port), '-no-window',
         '-no-audio', '-no-boot-anim', '-no-snapshot', '-gpu', 'swiftshader_indirect',
         '-memory', '3072'], stdout=log, stderr=subprocess.STDOUT)
    adb = [ADB, '-s', 'emulator-%d' % port]
    said(adb + ['wait-for-device'], timeout=600)
    for _ in range(200):
        if process.poll() is not None:
            sys.exit('l’émulateur « %s » s’est arrêté : voir son journal' % name)
        if said(adb + ['shell', 'getprop', 'sys.boot_completed'])[1].strip() == '1':
            return process, adb
        time.sleep(3)
    sys.exit('l’émulateur « %s » n’a pas fini de démarrer' % name)


def picture(adb, path):
    for _ in range(5):
        found = subprocess.run([str(part) for part in adb + ['exec-out', 'screencap', '-p']],
                               stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=60).stdout
        if found.startswith(PNG_SIGNATURE) and len(found) > 1024:
            path.write_bytes(found)
            return True
        time.sleep(3)
    return False


def tried(name, adb, trial, normal, report):
    """The checks made on the device, then the application of everyone."""
    must(adb + ['install', '-r', trial], timeout=600)
    said(adb + ['logcat', '-c'])
    must(adb + ['shell', 'am', 'start', '-n', BUNDLE_ID + '/.MainActivity'])
    results = None
    for _ in range(90):
        time.sleep(2)
        code, text = said(adb + ['shell', 'run-as', BUNDLE_ID, 'cat', 'files/color-essai.json'])
        if code == 0:
            try:
                results = json.loads(text)
                break
            except ValueError:
                pass
    (report / ('logcat-%s.txt' % name)).write_text(
        said(adb + ['logcat', '-d', '-s', 'flutter:I', 'AndroidRuntime:E', 'DEBUG:F'])[1],
        encoding='utf-8')
    (report / ('essai-integre-%s.json' % name)).write_text(
        json.dumps(results, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    passed = bool(results and results.get('passed'))
    print('%s : %s' % (name, 'essai intégré réussi' if passed else 'ESSAI INTÉGRÉ EN ÉCHEC'))
    print(json.dumps(results, indent=1, ensure_ascii=False))

    must(adb + ['uninstall', BUNDLE_ID])
    must(adb + ['install', '-r', normal], timeout=600)
    said(adb + ['logcat', '-c'])
    must(adb + ['shell', 'am', 'start', '-n', BUNDLE_ID + '/.MainActivity'])
    time.sleep(20)
    alive = said(adb + ['shell', 'pidof', BUNDLE_ID])[1].strip()
    fallen = said(adb + ['logcat', '-d', '-s', 'AndroidRuntime:E', 'DEBUG:F'])[1]
    (report / ('logcat-normale-%s.txt' % name)).write_text(fallen, encoding='utf-8')
    shown = picture(adb, report / ('ecran-%s.png' % name))
    print('%s : Color %s, écran %s' % (name, 'ouverte' if alive else 'FERMÉE',
                                       'gardé' if shown else 'non gardé'))
    return passed and bool(alive) and 'FATAL' not in fallen


def main():
    trial, normal, report = (Path(argument).resolve() for argument in sys.argv[1:4])
    report.mkdir(parents=True, exist_ok=True)
    states = {}
    for name, model, port in DEVICES:
        process, adb = started(name, model, port, report)
        states[name] = tried(name, adb, trial, normal, report)
        said(adb + ['emu', 'kill'])
        try:
            process.wait(timeout=60)
        except subprocess.TimeoutExpired:
            process.kill()
    (report / 'resultat.json').write_text(json.dumps(states, indent=2) + '\n')
    return 0 if all(states.values()) else 1


if __name__ == '__main__':
    sys.exit(main())
