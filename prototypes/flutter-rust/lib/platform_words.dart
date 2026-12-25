// SPDX-License-Identifier: MIT
// What changes with the device: a computer is clicked with a mouse, a tablet
// or a telephone is touched with a finger.
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'language.dart';

/// Replaces what [touchFirst] reads from the system, in tests only.
@visibleForTesting
bool? debugTouchFirstOverride;

/// Color is used with a finger first: on iPhone, iPad and Android. Read
/// from the system this program runs on, not from the platform Flutter
/// imitates in a test, which is Android there.
bool get touchFirst =>
    debugTouchFirstOverride ?? (Platform.isIOS || Platform.isAndroid);

/// « cet ordinateur », or « cet appareil » for a tablet or a telephone, in
/// the language of the interface.
String get thisDevice =>
    touchFirst ? languagePack.thisDevice : languagePack.thisComputer;

/// The names of the keys that a finger does not have, in every language.
final _keys = RegExp(
  r'(^|[^A-Za-zÀ-ÿ])'
  r'(Échap|Maj|Esc|Shift|Mayús|Umschalttaste|Umschalt|Maiusc)'
  r'([^A-Za-zÀ-ÿ]|$)',
);

/// [text] as a person with a finger reads it. On a computer it is given
/// back unchanged. On a tablet or a telephone « clique » becomes
/// « touche », « click » « tap », and the sentences about keys a finger does
/// not have — Échap, Maj, Esc, Shift — are left out.
String forTouch(String text) {
  if (!touchFirst) return text;
  final sentences = RegExp(r'[^.!?。！？]+[.!?。！？]*\s*').allMatches(text);
  final kept = [
    for (final sentence in sentences)
      if (!_keys.hasMatch(sentence[0]!)) sentence[0]!,
  ];
  var result = kept.join().trim();
  if (result.isEmpty) result = text;
  // The longer phrases first, so that « two clicks » is not « two taps »
  // by halves; « clicked » before « click ».
  for (final (mouse, finger) in [
    ...languagePack.touchWords,
  ]..sort((a, b) => b.$1.length.compareTo(a.$1.length))) {
    result = result.replaceAll(mouse, finger);
  }
  return result;
}
