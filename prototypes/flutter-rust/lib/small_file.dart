// SPDX-License-Identifier: MIT
// The small files of Color's own folder — the options, the last colours, the
// stamps of the child: a few lines of JSON each, read when Color starts,
// written whole or not at all.
import 'dart:convert';
import 'dart:io';

import 'app_folders.dart';
import 'recovery_location.dart';

class SmallFile {
  const SmallFile(this.file, {required this.maxBytes});
  final File file;

  /// Anything larger is not such a file.
  final int maxBytes;

  /// The studio waits for these files before its first frame: never longer
  /// than this, whatever stands at their place.
  static const patience = Duration(seconds: 2);

  static const optionsName = 'options.json';

  /// The file [name] of Color's folder. Throws without such a folder.
  static Future<SmallFile> inColorFolder(
    String name, {
    required int maxBytes,
  }) async {
    final support = (await applicationSupportFolder().timeout(patience)).path;
    final options = optionsFilePath(support, windows: Platform.isWindows);
    final folder = options.substring(0, options.length - optionsName.length);
    return SmallFile(File('$folder$name'), maxBytes: maxBytes);
  }

  /// Whether something that can be read stands there: an ordinary file only,
  /// since a pipe or a device of that name would be read without end.
  Future<bool> get exists async =>
      await FileSystemEntity.type(file.path) == FileSystemEntityType.file;

  /// What the file says; null without a file, or with one that is not JSON.
  Future<Object?> read() async {
    try {
      if (!await exists || await file.length() > maxBytes) return null;
      return jsonDecode(await file.readAsString());
    } catch (_) {
      return null;
    }
  }

  static String _written(Object json) =>
      '${const JsonEncoder.withIndent('  ').convert(json)}\n';

  /// How many bytes [json] takes in its file.
  static int sizeOf(Object json) => utf8.encode(_written(json)).length;

  /// Written beside its place, then moved there: a write that is cut short
  /// leaves the file of before. Throws when it cannot be written.
  Future<void> write(Object json) async {
    await file.parent.create(recursive: true);
    final temporary = File('${file.path}.nouveau');
    await temporary.writeAsString(_written(json), flush: true);
    // On Windows, an antivirus or an indexer that looks at the file at this
    // very moment keeps it from being replaced: a moment later it is free.
    for (var turn = 1; ; turn++) {
      try {
        await temporary.rename(file.path);
        return;
      } on FileSystemException {
        if (!Platform.isWindows || turn == 5) rethrow;
        await Future<void>.delayed(Duration(milliseconds: 40 * turn));
      }
    }
  }

  /// Keeps a copy of a file that is not understood: the next write would
  /// throw away for ever what a child made.
  Future<void> setAside() async {
    try {
      if (await exists) await file.copy('${file.path}.abime');
    } on FileSystemException {
      // Nothing more can be done for it.
    }
  }
}
