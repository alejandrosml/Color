// SPDX-License-Identifier: MIT
// A ZIP file written as it goes (Color 1.5), for « Tout exporter » : what a
// person opens with a double-click on any computer, tablet or telephone.
// Nothing is compressed: the pictures and the drawings already are. No part
// stays in memory once it is written.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

class ZipFile {
  ZipFile._(this._file, this._moment);

  /// A new archive at [path]; its files bear the date of [moment].
  static Future<ZipFile> create(String path, {DateTime? moment}) async =>
      ZipFile._(
        await File(path).open(mode: FileMode.write),
        moment ?? DateTime.now(),
      );

  final RandomAccessFile _file;
  final DateTime _moment;
  final _names = <String>{};
  final _directory = BytesBuilder(copy: false);
  int _count = 0;
  int _at = 0;

  int get count => _count;

  /// Without ZIP64, which older systems do not open.
  static const _most = 0xffffffff;

  static const _version = 20;

  /// The names are in UTF-8.
  static const _flags = 0x0800;

  /// Adds [bytes] under a name made of [folder], [stem] and [extension]: a
  /// name fit for every system, and followed by a number when it is taken.
  Future<void> add(
    String folder,
    String stem,
    String extension,
    Uint8List bytes, {
    DateTime? moment,
  }) async {
    final name = _free('$folder/${fileStem(stem)}', extension);
    final written = utf8.encode(name);
    final sum = crc32(bytes);
    final (time, date) = _dos(moment ?? _moment);
    if (_at + bytes.length + 2 * written.length + 128 + _directory.length >
            _most ||
        _count >= 0xffff) {
      throw const FileSystemException('Archive trop grande.');
    }
    final header = ByteData(30)
      ..setUint32(0, 0x04034b50, Endian.little)
      ..setUint16(4, _version, Endian.little)
      ..setUint16(6, _flags, Endian.little)
      ..setUint16(10, time, Endian.little)
      ..setUint16(12, date, Endian.little)
      ..setUint32(14, sum, Endian.little)
      ..setUint32(18, bytes.length, Endian.little)
      ..setUint32(22, bytes.length, Endian.little)
      ..setUint16(26, written.length, Endian.little);
    await _file.writeFrom(header.buffer.asUint8List());
    await _file.writeFrom(written);
    await _file.writeFrom(bytes);
    final entry = ByteData(46)
      ..setUint32(0, 0x02014b50, Endian.little)
      ..setUint16(4, _version, Endian.little)
      ..setUint16(6, _version, Endian.little)
      ..setUint16(8, _flags, Endian.little)
      ..setUint16(12, time, Endian.little)
      ..setUint16(14, date, Endian.little)
      ..setUint32(16, sum, Endian.little)
      ..setUint32(20, bytes.length, Endian.little)
      ..setUint32(24, bytes.length, Endian.little)
      ..setUint16(28, written.length, Endian.little)
      ..setUint32(42, _at, Endian.little);
    _directory
      ..add(entry.buffer.asUint8List())
      ..add(written);
    _at += 30 + written.length + bytes.length;
    _count++;
  }

  /// Writes the list of the files and closes the archive.
  Future<void> close() async {
    final directory = _directory.takeBytes();
    final end = ByteData(22)
      ..setUint32(0, 0x06054b50, Endian.little)
      ..setUint16(8, _count, Endian.little)
      ..setUint16(10, _count, Endian.little)
      ..setUint32(12, directory.length, Endian.little)
      ..setUint32(16, _at, Endian.little);
    await _file.writeFrom(directory);
    await _file.writeFrom(end.buffer.asUint8List());
    await _file.flush();
    await _file.close();
  }

  /// Closes the file as it is: the caller throws it away.
  Future<void> abandon() async {
    try {
      await _file.close();
    } on FileSystemException {
      // Already closed.
    }
  }

  String _free(String stem, String extension) {
    for (var number = 1; ; number++) {
      final name = number == 1 ? '$stem$extension' : '$stem $number$extension';
      if (_names.add(name.toLowerCase())) return name;
    }
  }

  static (int, int) _dos(DateTime moment) {
    final year = moment.year.clamp(1980, 2107);
    return (
      moment.hour << 11 | moment.minute << 5 | moment.second ~/ 2,
      (year - 1980) << 9 | moment.month << 5 | moment.day,
    );
  }

  static final _table = Uint32List.fromList([
    for (var n = 0; n < 256; n++)
      () {
        var c = n;
        for (var k = 0; k < 8; k++) {
          c = c & 1 != 0 ? 0xedb88320 ^ (c >> 1) : c >> 1;
        }
        return c;
      }(),
  ]);

  static int crc32(Uint8List bytes) {
    var c = 0xffffffff;
    for (final byte in bytes) {
      c = _table[(c ^ byte) & 0xff] ^ (c >> 8);
    }
    return c ^ 0xffffffff;
  }
}

/// [name] without what a system refuses in the name of a file, never empty.
String fileStem(String name) {
  final kept = name
      .replaceAll(RegExp(r'[\x00-\x1f\x7f/\\:*?"<>|]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceAll(RegExp(r'^\.+|[. ]+$'), '');
  if (kept.isEmpty) return 'Dessin';
  final runes = kept.runes.toList();
  return runes.length <= 80
      ? kept
      : String.fromCharCodes(runes.take(80)).trim();
}
