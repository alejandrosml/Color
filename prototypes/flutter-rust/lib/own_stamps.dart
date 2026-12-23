// SPDX-License-Identifier: MIT
// « Mes tampons » (Color 1.5): the stamps that a child makes of its own
// drawings. The core draws one from a picture (own_stamp.rs) and each sheet
// keeps the drawing of those posed on it: a sheet given to someone else, or
// a stamp taken off this list, loses nothing. This file holds the list that
// the child keeps, a small file beside the options, tampons.json.
import 'dart:io';

import 'language.dart';
import 'small_file.dart';
import 'stamp_drawings.dart';

export 'stamp_drawings.dart';

/// One stamp of the list: its [drawing] and the [name], a number, that it
/// keeps when others leave.
class OwnStamp {
  OwnStamp(this.name, this.drawing) : number = ownStampNumber(drawing);
  final int name;
  final String drawing;

  /// What stands for it in a sheet of this session.
  final int number;

  String get label => trf('Tampon {0}', ['$name']);
}

class OwnStamps {
  OwnStamps._(this._file, List<OwnStamp> stamps)
    : _stamps = List.unmodifiable(stamps);

  /// Stamps that are not kept anywhere: for tests, and a studio without a
  /// folder of its own.
  OwnStamps.memory() : this._(null, const []);

  final SmallFile? _file;

  /// The latest first, at most [capacity].
  List<OwnStamp> get stamps => _stamps;
  List<OwnStamp> _stamps;

  /// The one that [number] stands for, when the list still has it.
  OwnStamp? numbered(int number) =>
      _stamps.where((stamp) => stamp.number == number).firstOrNull;

  static const capacity = 40;
  bool get full => _stamps.length >= capacity;

  /// As many of the longest drawings as the list holds, and their numbers.
  static const _maxBytes = capacity * (maxStampDrawing + 64);

  /// The words of the drawing of a stamp: what the core writes, no more.
  static final _words = RegExp(
    r'^#[0-9a-f]{6},(#[0-9a-f]{6}|-),[0-9.]{1,8},[MLQCZ0-9. -]+'
    r'(;#[0-9a-f]{6},(#[0-9a-f]{6}|-),[0-9.]{1,8},[MLQCZ0-9. -]+)*$',
  );

  /// The stamps of Color's folder. Never fails, and never waits long:
  /// without the file there are none yet; with one that does not answer, the
  /// new ones are not written over it.
  static Future<OwnStamps> open() async {
    try {
      final file = await SmallFile.inColorFolder(
        'tampons.json',
        maxBytes: _maxBytes,
      );
      return OwnStamps._(file, await _read(file).timeout(SmallFile.patience));
    } catch (_) {
      return OwnStamps.memory();
    }
  }

  /// The stamps kept in [file].
  static Future<OwnStamps> openFile(File file) async {
    final small = SmallFile(file, maxBytes: _maxBytes);
    return OwnStamps._(small, await _read(small));
  }

  static Future<List<OwnStamp>> _read(SmallFile file) async {
    final json = await file.read();
    final names = <int>{};
    final entries = switch (json) {
      {'tampons': final List<Object?> entries} => entries,
      _ => null,
    };
    final stamps = [
      for (final entry in entries ?? const <Object?>[])
        if (entry case {'nom': final int name, 'dessin': final String drawing}
            when name > 0 &&
                name < 1000000 &&
                drawing.length <= maxStampDrawing &&
                _words.hasMatch(drawing) &&
                names.add(name))
          OwnStamp(name, drawing),
    ].take(capacity).toList();
    // Damaged, or written by a later Color: the drawings of a child stay
    // somewhere when this list is written again.
    if (entries == null || stamps.length < entries.length) {
      await file.setAside();
    }
    return stamps;
  }

  /// Keeps [drawing] first, under the first name that no other has; the one
  /// already there when it is the same. Its file is written by [written].
  OwnStamp add(String drawing) {
    for (final stamp in _stamps) {
      if (stamp.drawing == drawing) return stamp;
    }
    final names = {for (final stamp in _stamps) stamp.name};
    var name = 1;
    while (names.contains(name)) {
      name++;
    }
    final stamp = OwnStamp(name, drawing);
    _keep([stamp, ..._stamps.take(capacity - 1)]);
    return stamp;
  }

  void remove(OwnStamp stamp) => _keep([
    for (final other in _stamps)
      if (other.name != stamp.name) other,
  ]);

  Future<bool> _writing = Future.value(true);

  /// Whether the last list is on the disk, once it has been written.
  Future<bool> get written => _writing;

  // One write after the other, each whole or not at all.
  void _keep(List<OwnStamp> stamps) {
    _stamps = List.unmodifiable(stamps);
    final file = _file;
    if (file == null) return;
    _writing = _writing.then((_) async {
      try {
        await file.write({
          'tampons': [
            for (final stamp in stamps)
              {'nom': stamp.name, 'dessin': stamp.drawing},
          ],
        });
        return true;
      } catch (_) {
        return false;
      }
    });
  }
}
