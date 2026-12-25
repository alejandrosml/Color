#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Tidies this Mac after a version of Color is published: what the earlier
versions left goes, what is useful stays.

  ranger.py TRAVAIL              says what would go, and removes nothing
  ranger.py TRAVAIL --publiee    removes it: the newest version is published
  ranger.py TRAVAIL --si-publiee asks the App Store first, and removes it only
                                 if the newest version is the one it offers

The rule of the owner (21 December 2026): each new version replaces the one
before it on his disks. The newest is that of the newest folder
Color-<version>-sources of TRAVAIL. What goes:
  - the sources and the application of every earlier version;
  - the journals of the builds that are not of the newest version;
  - the old programs put aside in construction-mac/anciens-*;
  - in the folder of the tools: the working folders of every version, the
    products of cargo, the Rust of the telephones of another release than
    the newest one, the trial applications.
What never goes, whatever its age: the key of App Store Connect, the bundles
of Git, the team of Apple, the note of what was sent, the archives of Xcode
of the last version sent (they read its crash reports), the key and the
settings of Android, the tools themselves. Anything whose name this program
does not know is left alone, and is never followed through a link.

Written for the Python that a Mac may have: 3.8 or later.
"""
from pathlib import Path
import json
import os
import re
import shutil
import stat
import sys
import urllib.request

sys.path.insert(0, str(Path(__file__).resolve().parent))
from outils import give_room_back, local_build  # noqa: E402

VERSION = r'(\d+)\.(\d+)\.(\d+)[+-](\d+)'
SOURCES = re.compile(r'^Color-' + VERSION + r'-sources$')
HANDED = re.compile(r'^Color ' + VERSION + r' pour Mac(?: .*)?$')
WORKING = re.compile(r'^macos-color-' + VERSION + r'-(work|release|diagnostic-release)$')
RUST = re.compile(r'^(\d+)\.(\d+)\.(\d+)-[a-z0-9_]+-apple-darwin$')
JOURNAL = re.compile(r'^\d{8}T\d{6}Z(?:-[a-z-]+)?$')
# What anybody may ask of the App Store, without a key: the version it offers.
STORE = 'https://itunes.apple.com/lookup?id=6827959212&country=fr'


def version_of(match):
    return tuple(int(part) for part in match.groups()[:4])


def children(folder):
    return sorted(folder.iterdir()) if folder.is_dir() and not folder.is_symlink() else []


def what_goes(travail, local):
    """The newest version, and what is left of the others."""
    found = [(version_of(name), child) for child in children(travail)
             for name in [SOURCES.match(child.name)] if name]
    if not found:
        sys.exit('Aucun dossier Color-<version>-sources dans ' + str(travail) + '.')
    newest = max(found)[0]
    named = '%d.%d.%d+%d' % newest
    goes = [child for version, child in found if version < newest]
    for child in children(travail):
        name = HANDED.match(child.name)
        if name and version_of(name) < newest:
            goes.append(child)
    programs = travail / 'construction-mac'
    goes += [child for child in children(programs) if child.name.startswith('anciens-')]
    for child in children(programs / 'journal'):
        if not JOURNAL.match(child.name) or not child.is_dir():
            continue
        said = child / 'journal.txt'
        # A journal names the sources that it built; one that says nothing
        # is no use to anybody.
        text = said.read_text(encoding='utf-8', errors='replace') if said.is_file() else ''
        if named not in text:
            goes.append(child)
    for child in children(local):
        name = WORKING.match(child.name)
        if name or child.name == 'macos-color-cargo-target':
            goes.append(child)
    mobiles = local / 'mobiles'
    goes += [child for child in children(mobiles)
             if child.name in ('cargo-target', 'ios-applications', 'android-applications')
             or child.name.endswith('-work')]
    rusts = [(tuple(int(part) for part in name.groups()), child)
             for child in children(mobiles / 'rust' / 'rustup' / 'toolchains')
             for name in [RUST.match(child.name)] if name]
    goes += [child for release, child in rusts if release < max(rusts)[0]]
    return named, [child for child in goes if not child.is_symlink()]


def offered(address=STORE):
    """The version that the App Store offers, or None when it does not say."""
    try:
        with urllib.request.urlopen(address, timeout=30) as answer:
            return json.loads(answer.read().decode('utf-8'))['results'][0]['version']
    except (OSError, ValueError, LookupError):
        return None


def weight(folder):
    total = 0
    for place, _, names in os.walk(str(folder)):
        for name in names:
            try:
                total += os.lstat(os.path.join(place, name)).st_blocks * 512
            except OSError:
                pass
    return total


def remove(folder):
    def again(action, path, _):
        # What a tool made read-only is made writable, once.
        os.chmod(os.path.dirname(path), stat.S_IRWXU)
        if not os.path.islink(path):
            os.chmod(path, stat.S_IRWXU)
        action(path)
    # The same hook has another name since Python 3.12.
    hook = 'onexc' if sys.version_info >= (3, 12) else 'onerror'
    shutil.rmtree(str(folder), **{hook: again})


def main():
    arguments = [item for item in sys.argv[1:] if not item.startswith('--')]
    if len(arguments) != 1 or set(sys.argv[1:]) - set(arguments) - {'--publiee', '--si-publiee'}:
        sys.exit('Usage : ranger.py TRAVAIL [--publiee | --si-publiee]')
    travail, local = Path(arguments[0]).resolve(), local_build()
    newest, goes = what_goes(travail, local)
    published = '--publiee' in sys.argv
    if '--si-publiee' in sys.argv and not published:
        # Another place to ask is named only by the trial of this program.
        said = offered(os.environ.get('COLOR_APP_STORE', STORE))
        published = said == newest.split('+')[0]
        print('L’App Store propose la %s.' % said if said else 'L’App Store n’a pas répondu.')
        if not published:
            print('La %s n’y est pas encore : rien ne part.' % newest)
    print('Color %s reste. %s' % (newest, 'Ce qui part :' if published else 'Partiraient :'))
    total = 0
    for folder in goes:
        size = weight(folder)
        total += size
        print('  %8.1f Mo  %s' % (size / 1e6, folder))
        if published:
            remove(folder)
    print('%s : %.2f Go.' % ('Place rendue' if published else 'Place à rendre', total / 1e9))
    if published:
        said = give_room_back()
        if said:
            print(said)
    else:
        print('Rien n’a été touché. Une fois la version en ligne, tout cela part.')


if __name__ == '__main__':
    main()
