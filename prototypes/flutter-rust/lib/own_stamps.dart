// SPDX-License-Identifier: MIT
// « Mes tampons » (Color 1.5): the stamps that a child makes of its own
// drawings. The core draws one from a picture (own_stamp.rs) and each sheet
// keeps the drawing of those posed on it: a sheet given to someone else, or
// a stamp taken off this list, loses nothing. This file holds the drawings
// of the session, by number, and the list that the child keeps, a small file
// beside the options, tampons.json.
import 'dart:convert';
import 'dart:io';

import 'app_folders.dart';
import 'language.dart';
import 'recovery_location.dart';

/// What the core calls a stamp that carries its own drawing: EP_OWN_STAMP.
const ownStampParam = 0xffffffff;

/// The longest drawing of such a stamp, in bytes: MAX_DRAWING_BYTES.
const maxStampDrawing = 16384;

/// The number of the first stamp of one's own, for this session: the numbers
/// below are those of the catalogue.
const firstOwnStamp = 1 << 24;

final _drawings = <String>[];
final _numbers = <String, int>{};

/// The number that stands for [drawing] as long as Color is open: the same
/// drawing always has the same.
int ownStampNumber(String drawing) => _numbers.putIfAbsent(drawing, () {
  _drawings.add(drawing);
  return firstOwnStamp + _drawings.length - 1;
});

/// The drawing of the stamp [number], in the words of the catalogue of the
/// core; null for a stamp of the catalogue, or one never seen.
String? ownStampDrawing(int number) =>
    number >= firstOwnStamp && number - firstOwnStamp < _drawings.length
    ? _drawings[number - firstOwnStamp]
    : null;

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

  final File? _file;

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

  /// The stamps of Color's folder. Never fails, and never waits more than
  /// two seconds: without the file there are none yet.
  static Future<OwnStamps> open() async {
    try {
      final support = (await applicationSupportFolder().timeout(
        const Duration(seconds: 2),
      )).path;
      final options = optionsFilePath(support, windows: Platform.isWindows);
      return await openFile(
        File(
          '${options.substring(0, options.length - 'options.json'.length)}'
          'tampons.json',
        ),
      );
    } catch (_) {
      return OwnStamps.memory();
    }
  }

  /// The stamps kept in [file].
  static Future<OwnStamps> openFile(File file) async =>
      OwnStamps._(file, await _read(file));

  static Future<List<OwnStamp>> _read(File file) async {
    try {
      if (await FileSystemEntity.type(file.path) != FileSystemEntityType.file ||
          await file.length() > _maxBytes) {
        return const [];
      }
      final json = jsonDecode(await file.readAsString());
      if (json is! Map || json['tampons'] is! List) return const [];
      final names = <int>{};
      return [
        for (final entry in json['tampons'] as List)
          if (entry case {'nom': final int name, 'dessin': final String drawing}
              when name > 0 &&
                  name < 1000000 &&
                  drawing.length <= maxStampDrawing &&
                  _words.hasMatch(drawing) &&
                  names.add(name))
            OwnStamp(name, drawing),
      ].take(capacity).toList();
    } catch (_) {
      return const [];
    }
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
    final text =
        '${const JsonEncoder.withIndent('  ').convert({
          'tampons': [
            for (final stamp in stamps) {'nom': stamp.name, 'dessin': stamp.drawing},
          ],
        })}\n';
    _writing = _writing.then((_) async {
      try {
        await file.parent.create(recursive: true);
        final temporary = File('${file.path}.nouveau');
        await temporary.writeAsString(text, flush: true);
        await temporary.rename(file.path);
        return true;
      } catch (_) {
        return false;
      }
    });
  }
}
