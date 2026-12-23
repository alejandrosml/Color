// SPDX-License-Identifier: MIT
// The picture that « Sur une image » takes on an iPhone, an iPad or a Mac
// (Color 1.5): one of the photos of the device, whatever its format.
//
// The photos come through the panel of iOS, which shows them without giving
// Color access to the library: no permission is asked, and Color receives
// the one that was touched. A picture that Color does not read by itself —
// HEIC, as the iPhone makes them, WebP, TIFF — or larger than it takes is
// made again by the system as one that it reads. The other side is in Swift:
// apple/ColorPictures.swift, and ios/Runner/AppDelegate.swift for the photos.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'fit_to_screen.dart';
import 'language.dart';

const _filesChannel = MethodChannel('org.edupaint/files');

/// Where the picture is looked for.
enum ImageOrigin { photos, files }

/// Whether the system has pictures of its own beside the files.
bool get deviceHasPhotos => Platform.isIOS;

/// Whether the system reads more pictures than Color does by itself.
bool get systemReadsPictures => Platform.isIOS || Platform.isMacOS;

/// The panel of the photos: a copy of the one that was touched, in Color's
/// temporary folder, or null when the panel was closed.
Future<String?> choosePhotoOfDevice() =>
    _filesChannel.invokeMethod<String>('choosePhoto');

/// The picture at [path] as Color reads it, made by the system; null when
/// Color reads the file as it is, or when the system does not know it
/// either: Color then says what it thinks of it.
Future<Uint8List?> pictureMadeReadable(String path) async {
  if (!systemReadsPictures) return null;
  try {
    return await _filesChannel.invokeMethod<Uint8List>('readablePicture', {
      'path': path,
    });
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}

/// « Où est ton image ? » : among the photos, or in a file. Null when the
/// question is put away.
Future<ImageOrigin?> askImageOrigin(BuildContext context) =>
    showDialog<ImageOrigin>(
      context: context,
      builder: (dialogContext) => FitDialog(
        child: AlertDialog(
          key: const Key('imageOriginDialog'),
          title: Text(tr('Où est ton image ?')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton.icon(
                key: const Key('imageFromPhotos'),
                autofocus: true,
                onPressed: () =>
                    Navigator.pop(dialogContext, ImageOrigin.photos),
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(tr('Dans les photos')),
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                key: const Key('imageFromFiles'),
                onPressed: () =>
                    Navigator.pop(dialogContext, ImageOrigin.files),
                icon: const Icon(Icons.folder_outlined),
                label: Text(tr('Dans les fichiers')),
              ),
            ],
          ),
          actions: [
            TextButton(
              key: const Key('cancelImageOrigin'),
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(tr('Annuler')),
            ),
          ],
        ),
      ),
    );
