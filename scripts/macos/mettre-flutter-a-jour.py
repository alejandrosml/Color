#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Gives this Mac the Flutter that the newest sources of Color name.

  mettre-flutter-a-jour.py TRAVAIL

The SDK of the project (outils.py says where it is) goes to the release of
scripts/flutter-reference.json, with what builds for the Mac, the iPhone, the
iPad and Android, and the cache of the dependencies receives those of the
lock file. Everything comes from github.com, storage.googleapis.com and
pub.dev; the revision is compared with the one the sources name. Nothing is
built here, and an SDK whose files were changed is left as it is.

Older sources of Color are built with their own Flutter: this program goes
back to it just as well, when they are the newest ones of TRAVAIL.

Written for the Python that a Mac may have: 3.8 or later.
"""
from pathlib import Path
import shutil
import sys
import tempfile

sys.path.insert(0, str(Path(__file__).resolve().parent))
from mobiles_communs import (FLUTTER_SDK, PUB_CACHE, Failure, Journal, find_sources, flutter,  # noqa: E402
                             flutter_environment, flutter_reference, main_wrapper, output, run)


def main():
    travail = Path(sys.argv[1]).resolve()
    journal = Journal(travail, 'flutter')
    sources, version = find_sources(travail)
    release, revision = flutter_reference(sources)
    journal.say('Color %s se construit avec Flutter %s' % (version, release))
    journal.state(version=version, flutter=release, status='started')
    git = ['git', '-C', str(FLUTTER_SDK)]
    code, now = output(git + ['rev-parse', 'HEAD'])
    if code != 0:
        raise Failure('Le SDK Flutter est introuvable, ou illisible : %s' % now.strip()[-300:])
    code, changed = output(git + ['status', '--porcelain', '--untracked-files=no'])
    if code != 0 or changed.strip():
        raise Failure('Des fichiers du SDK Flutter ont été modifiés : je n’y touche pas. '
                      + changed.strip()[:300])
    if now.strip() == revision:
        journal.say('  Ce Mac l’a déjà.')
    else:
        journal.say('  Téléchargement de Flutter %s…' % release)
        run(journal, 'git-fetch', git + ['fetch', '--depth', '1', '--force',
                                         'https://github.com/flutter/flutter.git',
                                         'refs/tags/%s:refs/tags/%s' % (release, release)])
        code, named = output(git + ['rev-parse', release + '^{commit}'])
        if named.strip() != revision:
            raise Failure('Flutter %s n’a pas la révision attendue : %s' % (release, named.strip()[:60]))
        run(journal, 'git-checkout', git + ['checkout', '--detach', release])
    environment = flutter_environment()
    journal.say('  Dart et les outils du Mac, de l’iPhone, de l’iPad et d’Android…')
    flutter(journal, 'flutter-version', ['--version'], FLUTTER_SDK, environment)
    flutter(journal, 'flutter-precache', ['precache', '--macos', '--ios', '--android', '--no-web',
                                          '--no-linux', '--no-windows', '--no-fuchsia'],
            FLUTTER_SDK, environment)
    journal.say('  Les dépendances…')
    PUB_CACHE.mkdir(parents=True, exist_ok=True)
    app = sources / 'Color' / 'prototypes' / 'flutter-rust'
    with tempfile.TemporaryDirectory(prefix='color-dependances-') as folder:
        # The two files alone: the sources receive nothing.
        for name in ('pubspec.yaml', 'pubspec.lock'):
            shutil.copy2(str(app / name), folder)
        flutter(journal, 'flutter-pub-get', ['pub', 'get', '--enforce-lockfile'], folder, environment)
    code, text = output(git + ['rev-parse', 'HEAD'])
    code, changed = output(git + ['status', '--porcelain', '--untracked-files=no'])
    if text.strip() != revision or changed.strip():
        raise Failure('Le SDK Flutter n’est pas celui attendu après la mise à jour : %s %s'
                      % (text.strip(), changed.strip()[:200]))
    journal.state(status='passed')
    journal.say('\nTerminé. Flutter %s est prêt.' % release)


if __name__ == '__main__':
    main_wrapper(main)
