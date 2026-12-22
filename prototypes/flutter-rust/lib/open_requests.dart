// SPDX-License-Identifier: MIT
// A drawing that the system asks Color to open (Color 1.5): a double-click on
// its file in the Finder, a touch on it in Files, a drawing received by
// AirDrop or in a message. The other side is in Swift, in the AppDelegate of
// the Mac and the SceneDelegate of the iPhone and the iPad: what arrives
// before the studio is ready waits there until it asks.
//
// On an iPhone or an iPad a drawing of elsewhere comes as a copy, in Color's
// temporary folder: the studio puts it with the others before opening it.
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

const _openChannel = MethodChannel('org.edupaint/open');

/// One drawing to open.
class OpenRequest {
  const OpenRequest(this.path, {this.copy = false});

  final String path;

  /// Whether the file is a copy made for Color, which puts it in its own
  /// folder of drawings.
  final bool copy;

  static OpenRequest? of(Object? message) {
    if (message is! Map) return null;
    final path = message['path'];
    return path is String && path.isNotEmpty
        ? OpenRequest(path, copy: message['copy'] == true)
        : null;
  }
}

/// Where the requests of the system come from; a test gives its own.
typedef OpenRequests = Stream<OpenRequest> Function();

/// The requests of the system, those that waited first. One studio listens.
Stream<OpenRequest> systemOpenRequests() {
  if (!Platform.isMacOS && !Platform.isIOS) return const Stream.empty();
  late final StreamController<OpenRequest> requests;
  void add(Object? message) {
    final request = OpenRequest.of(message);
    if (request != null && !requests.isClosed) requests.add(request);
  }

  requests = StreamController<OpenRequest>(
    onListen: () async {
      _openChannel.setMethodCallHandler((call) async {
        if (call.method != 'open') throw MissingPluginException();
        add(call.arguments);
      });
      try {
        final waiting = await _openChannel.invokeListMethod<Object?>('ready');
        waiting?.forEach(add);
      } on PlatformException {
        // Nothing waits.
      } on MissingPluginException {
        // An engine without the channel, as in the tests.
      }
    },
    onCancel: () => _openChannel.setMethodCallHandler(null),
  );
  return requests.stream;
}
