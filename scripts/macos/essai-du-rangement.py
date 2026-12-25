#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Tries ranger.py and outils.py on folders made for it: what must go goes,
what must stay stays, and nothing goes without --publiee.

  essai-du-rangement.py
"""
from pathlib import Path
import json
import os
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import outils  # noqa: E402

STAYS = [
    'T/Color-1.4.1+46-sources/Color/README.md',
    'T/Color 1.4.1+46 pour Mac/Color.app/Contents/Info.plist',
    'T/Color-notes/lire.txt',
    'T/cle-app-store-connect/AuthKey.p8',
    'T/depot-git/color-dev-complet-1.4.0+45.bundle',
    'T/construction-mac/construire-color.py',
    'T/construction-mac/journal/rust.log',
    'T/construction-mac/journal/20261221T223445Z/journal.txt',
    'L/flutter-toolchain/flutter/bin/flutter',
    'L/macos-clean-pub-cache/hosted/a',
    'L/mobiles/equipe-apple.txt',
    'L/mobiles/app-store-envoyes.json',
    'L/mobiles/app-store-ios/Color.xcarchive/Info.plist',
    'L/mobiles/android-user/debug.keystore',
    'L/mobiles/android-sdk/ndk/a',
    'L/mobiles/rust/rustup/toolchains/1.100.1-aarch64-apple-darwin/bin/rustc',
    'ailleurs/precieux.txt',
]
GOES = [
    'T/Color-1.4.0+45-sources/Color/README.md',
    'T/Color-1.3.0+44-sources/Color/README.md',
    'T/Color 1.4.0+45 pour Mac/Color.app/Contents/Info.plist',
    'T/construction-mac/anciens-1.4.0+45/envoyer-app-store.py',
    'T/construction-mac/journal/20261212T111822Z-app-store/journal.txt',
    'T/construction-mac/journal/20261212T104756Z/etat.json',
    'L/macos-color-1.4.0-45-release/Color.app/a',
    'L/macos-color-1.4.1-46-work/lib/main.dart',
    'L/macos-color-cargo-target/release/a',
    'L/mobiles/cargo-target/a',
    'L/mobiles/ios-applications/Color.app/a',
    'L/mobiles/app-store-ios-1.4.1-46-work/a',
    'L/mobiles/rust/rustup/toolchains/1.99.0-aarch64-apple-darwin/bin/rustc',
    'L/mobiles/rust/rustup/toolchains/1.100.0-aarch64-apple-darwin/bin/rustc',
]


def main():
    failures = []

    def expect(right, what):
        print(('  ok      ' if right else '  ÉCHEC   ') + what)
        if not right:
            failures.append(what)

    with tempfile.TemporaryDirectory(prefix='color-rangement-') as temporary:
        root = Path(temporary).resolve()
        for name in STAYS + GOES:
            path = root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text('Color-1.4.1+46-sources' if '20261221' in name else 'Color-1.4.0+45-sources',
                            encoding='utf-8')
        # A link under the name of an old version leads out: never followed.
        (root / 'T' / 'Color-1.2.0+43-sources').symlink_to(root / 'ailleurs')
        # What a tool made read-only goes all the same.
        locked = root / 'L' / 'macos-color-cargo-target' / 'release'
        locked.chmod(0o500)

        def run(*options):
            done = subprocess.run([sys.executable, str(HERE / 'ranger.py'), str(root / 'T')] + list(options),
                                  env=dict(os.environ, COLOR_LOCAL_BUILD=str(root / 'L')),
                                  stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True)
            return done.returncode, done.stdout

        code, said = run()
        expect(code == 0 and 'Rien n’a été touché' in said, 'sans --publiee, il dit seulement')
        expect(all((root / name).exists() for name in STAYS + GOES), 'et tout est encore là')
        code, said = run('--publie')
        expect(code != 0 and all((root / name).exists() for name in GOES), 'une option mal écrite n’ôte rien')
        store = root / 'magasin.json'
        os.environ['COLOR_APP_STORE'] = store.as_uri()
        code, said = run('--si-publiee')
        expect(code == 0 and 'n’a pas répondu' in said and all((root / name).exists() for name in GOES),
               'l’App Store muet : rien ne part')
        store.write_text(json.dumps({'results': [{'version': '1.4.0'}]}), encoding='utf-8')
        code, said = run('--si-publiee')
        expect(code == 0 and 'pas encore' in said and all((root / name).exists() for name in GOES),
               'l’App Store propose encore l’ancienne : rien ne part')
        store.write_text(json.dumps({'results': [{'version': '1.4.1'}]}), encoding='utf-8')
        code, said = run('--si-publiee')
        expect(code == 0 and 'propose la 1.4.1' in said, 'l’App Store la propose : il range' + ('' if code == 0 else ' : ' + said[-400:]))
        for name in GOES:
            expect(not (root / name).exists(), 'parti : ' + name)
        for name in STAYS:
            expect((root / name).exists(), 'resté : ' + name)
        expect((root / 'T' / 'Color-1.2.0+43-sources').is_symlink(), 'le lien n’est ni suivi ni ôté')
        code, said = run('--publiee')
        expect(code == 0 and '0.00 Go' in said, 'une seconde fois, il n’a plus rien à faire')

        # Where the tools are.
        named = dict(os.environ)
        os.environ.pop('COLOR_LOCAL_BUILD', None)
        settings = root / 'outils.json'
        expect(outils.local_build(settings) == Path.home() / 'Color-construction', 'sans réglage, le dossier par défaut')
        settings.write_text(json.dumps({'dossier': str(root / 'L')}), encoding='utf-8')
        expect(outils.local_build(settings) == root / 'L', 'avec un réglage, le dossier nommé')
        settings.write_text(json.dumps({'dossier': '/Volumes/Color-absent/build',
                                        'image': '/Volumes/Disque Absent/Color-outils.sparsebundle'}),
                            encoding='utf-8')
        try:
            outils.local_build(settings)
            expect(False, 'le disque absent est dit')
        except SystemExit as stopped:
            expect('« Disque Absent »' in str(stopped) and 'pas branché' in str(stopped), 'le disque absent est dit')
        # The image is closed, then made smaller; still in use, it is left as it is.
        fake, calls = root / 'hdiutil', root / 'appels.txt'
        image = root / 'Outils.sparsebundle'
        image.mkdir()
        settings.write_text(json.dumps({'dossier': '/Volumes/Color-absent/build', 'image': str(image)}),
                            encoding='utf-8')
        kept = outils.HDIUTIL, outils.time.sleep, outils._let_go
        outils.HDIUTIL, outils.time.sleep = str(fake), lambda _seconds: None
        fake.write_text('#!/bin/sh\necho "$@" >> "%s"\n' % calls, encoding='utf-8')
        fake.chmod(0o755)
        said = outils.give_room_back(settings)
        expect('resserrée à ce' in said and calls.read_text().startswith('compact ' + str(image)),
               'l’image fermée est resserrée')
        calls.unlink()
        expect(outils._let_go(root / 'L') and calls.read_text().startswith('detach ' + str(root / 'L')),
               'une image ouverte est d’abord fermée')
        outils._let_go = lambda _volume: False
        calls.unlink()
        said = outils.give_room_back(settings)
        expect('encore utilisée' in said and not calls.exists(), 'une image encore utilisée est laissée')
        outils.HDIUTIL, outils.time.sleep, outils._let_go = kept
        settings.write_text(json.dumps({'dossier': str(root / 'L')}), encoding='utf-8')
        expect(outils.give_room_back(settings) is None, 'sans image, rien à resserrer')
        os.environ.clear()
        os.environ.update(named)
    print('\n%s' % ('Tout est rangé comme prévu.' if not failures else '%d échec(s).' % len(failures)))
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
