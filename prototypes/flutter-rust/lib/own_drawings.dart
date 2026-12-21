// SPDX-License-Identifier: MIT
// Color's own folder of drawings on a tablet or a telephone, and the way its
// drawings are named so that an update never loses them (Color 1.4.1).
//
// The iPhone and the iPad give an application a new folder at each update:
// the files follow, their full path does not. A path kept from one session
// to the next names nothing any more. What is kept is therefore the name of
// the drawing in Color's folder, and the folder is asked again each time.
import 'dart:io';

class OwnDrawings {
  OwnDrawings(Directory folder) : folder = folder.absolute;

  /// Where the drawings are for this session.
  final Directory folder;

  static const _mark = 'color:dessins/';
  static const extension = '.edupaint';

  static List<String> _parts(String path) =>
      (Platform.isWindows ? path.replaceAll('\\', '/') : path)
          .split('/')
          .where((part) => part.isNotEmpty)
          .toList();

  static bool _isName(String name) =>
      name.isNotEmpty &&
      name != '.' &&
      name != '..' &&
      !name.contains('/') &&
      !(Platform.isWindows && name.contains('\\'));

  /// The path today of the drawing [name] of this folder.
  String pathOf(String name) => '${folder.path}${Platform.pathSeparator}$name';

  /// The name of the drawing at [path] when it lies in this folder, or did
  /// before an update moved it: the same folder of the documents, under a
  /// road that is no longer. Null for a file of anywhere else.
  String? nameOf(String path) {
    final here = _parts(folder.path);
    final parts = _parts(path);
    if (here.length < 2 || parts.length < 3 || !_isName(parts.last)) {
      return null;
    }
    // « Documents/Dessins », whatever comes before.
    return parts[parts.length - 2] == here.last &&
            parts[parts.length - 3] == here[here.length - 2]
        ? parts.last
        : null;
  }

  /// What is written down for [path], and still means it after an update.
  String kept(String path) {
    final name = nameOf(path);
    return name == null ? path : '$_mark$name';
  }

  /// The path today of what was written down, by this version or by one
  /// that kept full paths.
  String found(String kept) {
    if (kept.startsWith(_mark)) {
      final name = kept.substring(_mark.length);
      return _isName(name) ? pathOf(name) : kept;
    }
    final name = nameOf(kept);
    return name == null ? kept : pathOf(name);
  }
}
