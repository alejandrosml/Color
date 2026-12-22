#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""The Flutter that Color is built with: the release of flutter-reference.json.

  flutter-reference.py --version      the release (a tag of flutter/flutter)
  flutter-reference.py --revision     its full revision
  flutter-reference.py --verify SDK   is this SDK that release, unchanged?

Nothing is installed, updated or downloaded here.

Exit codes: 0 yes, 1 no, 2 the question could not be answered.

Written for the Python that a Mac may have: 3.8 or later.
"""
from pathlib import Path
import argparse
import json
import subprocess
import sys

REFERENCE = Path(__file__).with_name('flutter-reference.json')


def reference():
    data = json.loads(REFERENCE.read_text(encoding='utf-8'))
    for name in ['flutter_version', 'dart_version']:
        parts = data[name].split('.')
        if len(parts) != 3 or not all(part.isdigit() for part in parts):
            raise ValueError(name + ' is not a release number: ' + repr(data[name]))
    for name in ['flutter_revision', 'flutter_engine_revision']:
        if len(data[name]) != 40 or any(letter not in '0123456789abcdef' for letter in data[name]):
            raise ValueError(name + ' is not a full revision')
    return data


def verify(sdk, data):
    """Why this SDK is not the reference, or None when it is."""
    def git(*arguments):
        return subprocess.run(['git', '-C', str(sdk)] + list(arguments), stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, universal_newlines=True, timeout=120)
    try:
        revision, changes = git('rev-parse', 'HEAD'), git('status', '--porcelain', '--untracked-files=no')
    except (OSError, subprocess.TimeoutExpired) as error:
        return 'git does not answer (' + str(error) + ')'
    if revision.returncode != 0 or changes.returncode != 0:
        return 'it is not a clone of Flutter: ' + (revision.stdout + changes.stdout).strip()[:200]
    if revision.stdout.strip() != data['flutter_revision']:
        return 'its revision is not that of %s: %s' % (data['flutter_version'], revision.stdout.strip())
    if changes.stdout.strip():
        return 'its files were changed: ' + changes.stdout.strip()[:200]
    return None


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    question = parser.add_mutually_exclusive_group(required=True)
    question.add_argument('--version', action='store_true')
    question.add_argument('--revision', action='store_true')
    question.add_argument('--verify', metavar='SDK')
    arguments = parser.parse_args()
    try:
        data = reference()
    except (OSError, ValueError, KeyError) as error:
        print('flutter-reference.json cannot be used: %s' % error, file=sys.stderr)
        return 2
    if arguments.version:
        print(data['flutter_version'])
    elif arguments.revision:
        print(data['flutter_revision'])
    else:
        reason = verify(arguments.verify, data)
        if reason:
            print('This Flutter is not the one of Color: ' + reason, file=sys.stderr)
            return 1
        print('Flutter %s, revision %s' % (data['flutter_version'], data['flutter_revision']))
    return 0


if __name__ == '__main__':
    sys.exit(main())
