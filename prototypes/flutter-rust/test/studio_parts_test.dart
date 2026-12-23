// SPDX-License-Identifier: MIT
// The studio is one state cut into parts (Color 1.5). Each part names, after
// « on », those that it uses, and the compiler holds that border; what no
// compiler holds is their size. A file that has to be read whole before a
// line of it can be changed is what the cut was made against.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final parts = {
    for (final file in Directory('lib').listSync().whereType<File>())
      if (file.path.endsWith('.dart'))
        file.uri.pathSegments.last: file.readAsLinesSync(),
  }..removeWhere((_, lines) => !lines.contains("part of 'main.dart';"));

  test('a part of the studio stays small enough to be read', () {
    expect(parts, hasLength(greaterThanOrEqualTo(14)));
    for (final MapEntry(key: name, value: lines) in parts.entries) {
      expect(lines.length, lessThan(1800), reason: '$name: cut it again');
      expect(
        lines.takeWhile((line) => !line.startsWith('part of')),
        hasLength(greaterThan(1)),
        reason: '$name says at its head what it is for',
      );
    }
    expect(
      File('lib/main.dart').readAsLinesSync().length,
      lessThan(500),
      reason: 'main.dart starts the application; the studio is in its parts',
    );
  });

  test('the parts are read from the bottom up', () {
    // The order in which the state wears them: a part can only use those
    // before it.
    final worn = RegExp(r'with([\s\S]*?)\{')
        .firstMatch(parts['studio_galets.dart']!.join('\n'))![1]!
        .split(',')
        .map((name) => name.trim())
        .toList();
    expect(worn.toSet(), hasLength(worn.length));
    for (final MapEntry(key: name, value: lines) in parts.entries) {
      final text = lines.join('\n');
      for (final match in RegExp(
        r'^mixin (\w+)\s+on\s+([\s\S]*?)\{',
        multiLine: true,
      ).allMatches(text)) {
        final rank = worn.indexOf(match[1]!);
        expect(rank, isNonNegative, reason: '$name is worn by the studio');
        for (final used in match[2]!.split(',').map((name) => name.trim())) {
          if (used == '_StudioCore') continue;
          expect(worn.indexOf(used), lessThan(rank), reason: '$name: $used');
        }
      }
    }
  });
}
