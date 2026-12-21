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


def _said(command):
    try:
        done = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                              universal_newlines=True, timeout=300)
        return done.returncode, done.stdout.strip()
    except (OSError, subprocess.TimeoutExpired) as error:
        return 127, str(error)


def _let_go(volume):
    # Something may still read there: the image then stays until it is
    # ejected in the Finder, or until the Mac stops. Nothing is forced.
    os.chdir('/')
    for _ in range(6):
        code, _said_so = _said([HDIUTIL, 'detach', str(volume), '-quiet'])
        if code == 0:
            return
        time.sleep(5)
    print('L’image des outils reste ouverte (« %s ») : l’éjecter dans le Finder avant de'
          ' débrancher le disque.' % volume.name)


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
