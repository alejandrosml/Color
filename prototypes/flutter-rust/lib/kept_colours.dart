// SPDX-License-Identifier: MIT
// The colours a child chose last, kept from one session to the next
// (Color 1.1): those it mixed or invented come back with the others. A
// small file beside the options, couleurs.json; without it, they last as
// long as the session.
import 'dart:io';

import 'small_file.dart';

class KeptColours {
  KeptColours._(this._file, List<int> colours)
    : _colours = List.unmodifiable(colours);

  /// Colours that are not kept anywhere: for tests, and a studio without a
  /// folder of its own.
  KeptColours.memory([List<int> colours = const []]) : this._(null, colours);

  final SmallFile? _file;

  /// The latest first, at most [capacity]: those read, then those kept.
  List<int> get colours => _colours;
  List<int> _colours;

  static const capacity = 16;

  /// A file of colours is a few lines: anything larger is not one.
  static const _maxBytes = 4096;

  /// The colours of Color's folder. Never fails, and never waits long:
  /// without the file there are none yet.
  static Future<KeptColours> open() async {
    try {
      final file = await SmallFile.inColorFolder(
        'couleurs.json',
        maxBytes: _maxBytes,
      );
      return KeptColours._(file, await _read(file).timeout(SmallFile.patience));
    } catch (_) {
      return KeptColours.memory();
    }
  }

  /// The colours kept in [file].
  static Future<KeptColours> openFile(File file) async {
    final small = SmallFile(file, maxBytes: _maxBytes);
    return KeptColours._(small, await _read(small));
  }

  static final _written = RegExp(r'^#[0-9a-f]{6}$');

  static Future<List<int>> _read(SmallFile file) async =>
      switch (await file.read()) {
        {'couleurs': final List<Object?> values} => [
          for (final value in values)
            if (value is String && _written.hasMatch(value.toLowerCase()))
              int.parse(value.substring(1), radix: 16),
        ].take(capacity).toList(),
        _ => [],
      };

  Future<void> _writing = Future<void>.value();

  /// Keeps [colours], one write after the other; a write that fails keeps
  /// the colours of before, and says nothing: they are a convenience.
  Future<void> keep(List<int> colours) {
    _colours = List.unmodifiable(colours.take(capacity));
    final file = _file;
    if (file == null) return Future<void>.value();
    return _writing = _writing.then((_) async {
      try {
        await file.write({
          'couleurs': [
            for (final rgb in colours.take(capacity))
              '#${rgb.toRadixString(16).padLeft(6, '0')}',
          ],
        });
      } catch (_) {}
    });
  }
}
