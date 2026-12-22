// SPDX-License-Identifier: MIT
// A drawing that the person chose in a panel, kept within reach from one
// start of Color to the next (Color 1.5).
//
// macOS lets a sandboxed Color read and write a file because the person
// chose it, and forgets it when Color ends: a card of « Mes dessins » could
// then only open Color's own copy, and « Enregistrer » asked again where to
// put the drawing. Color now keeps, with the card, the bookmark that macOS
// makes of the file; it opens nothing else, and finds the file again even
// moved or renamed. The other side is macos/Runner/MainFlutterWindow.swift.
//
// On the other systems a path is enough: there is nothing to keep.
import 'dart:io';

import 'package:flutter/services.dart';

const _filesChannel = MethodChannel('org.edupaint/files');

/// What gives back the access to the file at [path] later, or null when the
/// system gives none: a drawing never fails for it.
Future<Uint8List?> keepFileAccess(String path) async {
  if (!Platform.isMacOS) return null;
  try {
    return await _filesChannel.invokeMethod<Uint8List>('keepAccess', {
      'path': path,
    });
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}

/// Where the file that [access] was kept for is now, ready to be read and
/// written; null when it is out of reach.
Future<String?> regainFileAccess(Uint8List access) async {
  if (!Platform.isMacOS) return null;
  try {
    return await _filesChannel.invokeMethod<String>('regainAccess', {
      'access': access,
    });
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}
