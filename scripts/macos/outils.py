# SPDX-License-Identifier: MIT
"""Where the tools that build Color are kept on this Mac.

The pinned Flutter, the cache of the dependencies, the Rust of the
telephones, the Android SDK and the working folders weigh some fifteen
gigabytes. They live together in one folder, which is, in this order:

  1. the one that COLOR_LOCAL_BUILD names;
  2. the one of outils.json, beside this program: { "dossier": "..." }, and
     when that folder is inside a disk image, { "image": "..." } too: the
     image is attached for the time of the program, then let go;
  3. ~/Color-construction.

An external disk in exFAT keeps neither links nor permissions, which these
tools need: there, they are in a disk image (APFS), one file that can be put
away or thrown away whole.

Written for the Python that a Mac may have: 3.8 or later.
"""
from pathlib import Path
import atexit
import json
import os
import subprocess
import sys
import time

SETTINGS = Path(__file__).resolve().parent / 'outils.json'
HDIUTIL = '/usr/bin/hdiutil'
OPEN = '/usr/bin/open'


def _said(command, timeout=300):
    try:
        done = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                              universal_newlines=True, timeout=timeout)
        return done.returncode, done.stdout.strip()
    except (OSError, subprocess.TimeoutExpired) as error:
        return 127, str(error)


def _let_go(volume):
    """Lets the image go; says whether it is closed."""
    # Something may still read there: the image then stays until it is
    # ejected in the Finder, or until the Mac stops. Nothing is forced.
    os.chdir('/')
    if not volume.is_dir():
        return True
    for _ in range(6):
        code, _said_so = _said([HDIUTIL, 'detach', str(volume), '-quiet'])
        if code == 0:
            return True
        time.sleep(5)
    print('L’image des outils reste ouverte (« %s ») : l’éjecter dans le Finder avant de'
          ' débrancher le disque.' % volume.name)
    return False


def give_room_back(settings=SETTINGS):
    """An image grows with what is written there, and keeps its size when
    files go: once closed, it is made as small as what it holds. Says what
    happened in a sentence, or None when the tools are in no image."""
    if not Path(settings).is_file():
        return None
    said = json.loads(Path(settings).read_text(encoding='utf-8'))
    if not said.get('image') or not Path(said['image']).exists():
        return None
    if not _let_go(Path(*Path(said['dossier']).parts[:3])):
        return 'L’image des outils est encore utilisée : elle sera resserrée une autre fois.'
    code, text = _said([HDIUTIL, 'compact', said['image'], '-batteryallowed'], timeout=3600)
    if code != 0:
        return 'L’image des outils n’a pas été resserrée : ' + text[-300:]
    return 'L’image des outils est resserrée à ce qu’elle contient.'


def local_build(settings=SETTINGS):
    """The folder of the tools, ready to be used; stops with a plain sentence
    when the disk that holds it is not there."""
    named = os.environ.get('COLOR_LOCAL_BUILD')
    if named:
        return Path(named)
    if not Path(settings).is_file():
        return Path.home() / 'Color-construction'
    said = json.loads(Path(settings).read_text(encoding='utf-8'))
    folder = Path(said['dossier'])
    image = Path(said['image']) if said.get('image') else None
    if folder.is_dir() or image is None:
        return folder
    if not image.exists():
        disk = image.parts[2] if len(image.parts) > 2 and image.parts[1] == 'Volumes' else None
        sys.exit('Les outils de Color sont sur le disque « %s », qui n’est pas branché.'
                 ' Branche-le, puis relance.' % disk if disk else
                 'L’image des outils de Color est introuvable : %s' % image)
    code, text = _said([HDIUTIL, 'attach', str(image), '-nobrowse', '-owners', 'on'])
    if code != 0 or not folder.is_dir():
        # macOS 27.2 refused that command for an image which the Finder opens
        # well (26 December 2026): opened as by a double click, then.
        _said([OPEN, '-g', str(image)])
        for _ in range(30):
            if folder.is_dir():
                code = 0
                break
            time.sleep(1)
    if code != 0 or not folder.is_dir():
        sys.exit('L’image des outils de Color ne s’ouvre pas : %s\n%s' % (image, text[-600:]))
    volume = Path(*folder.parts[:3])
    try:
        # Spotlight has nothing to look for here, and would hold the image.
        (volume / '.metadata_never_index').touch()
    except OSError:
        pass
    # The programs that this one starts find the folder there, and leave the
    # image alone: the first one attached it, the first one lets it go.
    os.environ['COLOR_LOCAL_BUILD'] = str(folder)
    atexit.register(_let_go, volume)
    return folder
