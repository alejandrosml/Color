// SPDX-License-Identifier: MIT
// Where the studio keeps its drawings, found before its first image (Color
// 1.5): the folder of the recovery copy and « Mes dessins ». Most starts have
// no drawing to take up again. Known beforehand, the studio is ready in its
// first image; found out afterwards, that image showed every button greyed,
// and everything was painted again a moment later.
import 'dart:async';
import 'dart:io';

import 'app_folders.dart';
import 'gallery_storage.dart';
import 'project_storage.dart';
import 'recovery_location.dart';
import 'small_file.dart';
import 'studio_files.dart';

final class StudioStart {
  const StudioStart({required this.storage, required this.gallery});

  /// Holds no recovery copy: there is nothing to ask.
  final ProjectStorage storage;
  final GalleryStorage gallery;

  /// Null when a drawing may wait to be taken up again, when a folder cannot
  /// be reached, or when the disk takes too long: the studio then looks for
  /// itself, once it is shown, and asks or says what is wrong.
  static Future<StudioStart?> open(StudioFiles files) =>
      _open(files).timeout(SmallFile.patience, onTimeout: () => null);

  static Future<StudioStart?> _open(StudioFiles files) async {
    try {
      final support = (await applicationSupportFolder()).path;
      final storage = recoveryIn(support);
      if (await storage.mayHoldRecovery()) return null;
      return StudioStart(
        storage: storage,
        gallery: await galleryIn(support, files),
      );
    } catch (_) {
      return null;
    }
  }

  /// The recovery copy of the studio whose own folder is [support].
  static ProjectStorage recoveryIn(String support) => ProjectStorage(
    recoveryDirectory: Directory(
      recoveryDirectoryPath(support, windows: Platform.isWindows),
    ),
  );

  /// « Mes dessins » of the studio whose own folder is [support].
  static Future<GalleryStorage> galleryIn(
    String support,
    StudioFiles files,
  ) async => GalleryStorage(
    directory: Directory(
      galleryDirectoryPath(support, windows: Platform.isWindows),
    ),
    ownDrawings: await _ownDrawings(files),
  );

  // Null where there is no such folder, or none for the moment: the album
  // is then what it is on a computer.
  static Future<Directory?> _ownDrawings(StudioFiles files) async {
    try {
      return await files.ownDrawingsHere();
    } catch (_) {
      return null;
    }
  }
}
