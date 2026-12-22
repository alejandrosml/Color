// SPDX-License-Identifier: MIT
// The language of the interface. Color is written in French: every sentence
// of the interface is in French in the code, and `tr` gives it in the
// language of the interface, from the pack of that language (one file of
// languages/ for each: its sentences, its dates, its keyboard, its privacy
// policy). A sentence missing from a pack stays in French, which a test
// forbids.
import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter/foundation.dart';

import 'languages/brazilian.dart';
import 'languages/dutch.dart';
import 'languages/english.dart';
import 'languages/french.dart';
import 'languages/german.dart';
import 'languages/italian.dart';
import 'languages/japanese.dart';
import 'languages/korean.dart';
import 'languages/language_pack.dart';
import 'languages/portuguese.dart';
import 'languages/russian.dart';
import 'languages/simplified_chinese.dart';
import 'languages/spanish.dart';
import 'languages/traditional_chinese.dart';

/// The languages of Color. Their order is that of the voices of the core
/// (voice.rs): one more is added at the end, none is moved.
enum AppLanguage {
  french('fr', 'Français', 'fr-FR', frenchPack),
  english('en', 'English', 'en-GB', englishPack),
  spanish('es', 'Español', 'es-ES', spanishPack),
  portuguese('pt-PT', 'Português (Portugal)', 'pt-PT', portuguesePack),
  german('de', 'Deutsch', 'de-DE', germanPack),
  italian('it', 'Italiano', 'it-IT', italianPack),
  dutch('nl', 'Nederlands', 'nl-NL', dutchPack),
  brazilian('pt-BR', 'Português (Brasil)', 'pt-BR', brazilianPack),
  russian('ru', 'Русский', 'ru-RU', russianPack),
  japanese('ja', '日本語', 'ja-JP', japanesePack),
  korean('ko', '한국어', 'ko-KR', koreanPack),
  simplifiedChinese('zh-Hans', '简体中文', 'zh-CN', simplifiedChinesePack),
  traditionalChinese('zh-Hant', '繁體中文', 'zh-TW', traditionalChinesePack);

  const AppLanguage(this.code, this.ownName, this.voice, this.pack);

  /// The code of the language, as the options file writes it.
  final String code;

  /// Its name in itself, whatever the language of the interface.
  final String ownName;

  /// The voice asked of the device by « Color parle ».
  final String voice;

  final LanguagePack pack;

  Locale get locale {
    final parts = code.split('-');
    if (parts.length == 1) return Locale(code);
    return parts[1].length == 4
        ? Locale.fromSubtags(languageCode: parts[0], scriptCode: parts[1])
        : Locale(parts[0], parts[1]);
  }
}

/// What the adult chose in the options: the language of the device, or one of
/// those of Color, in the order the options show them — that of the site of
/// its author.
enum LanguageChoice {
  device(null),
  french(AppLanguage.french),
  english(AppLanguage.english),
  spanish(AppLanguage.spanish),
  german(AppLanguage.german),
  italian(AppLanguage.italian),
  dutch(AppLanguage.dutch),
  brazilian(AppLanguage.brazilian),
  portuguese(AppLanguage.portuguese),
  russian(AppLanguage.russian),
  japanese(AppLanguage.japanese),
  korean(AppLanguage.korean),
  simplifiedChinese(AppLanguage.simplifiedChinese),
  traditionalChinese(AppLanguage.traditionalChinese);

  const LanguageChoice(this.language);

  /// The language chosen; null for that of the device.
  final AppLanguage? language;

  /// How the options file writes it.
  String get key => language?.code ?? 'appareil';

  static LanguageChoice fromKey(Object? key) => values.firstWhere(
    (choice) => choice.key == key,
    orElse: () => LanguageChoice.device,
  );
}

/// The language of the device in a test: French, as the tests are written.
/// flutter_test_config.dart sets it; null reads the device.
@visibleForTesting
AppLanguage? debugDeviceLanguage;

/// The regions that read the Portuguese of Portugal, and the Chinese in
/// traditional characters; the others read that of Brazil, and simplified
/// characters.
const _portugueseRegions = {'PT', 'AO', 'MZ', 'CV', 'GW', 'ST', 'TL', 'MO'};
const _traditionalRegions = {'TW', 'HK', 'MO'};

/// The language of Color that [locale] reads; null when it speaks none.
AppLanguage? languageFor(Locale locale) {
  final language = locale.languageCode.toLowerCase();
  final region = locale.countryCode?.toUpperCase();
  final code = switch (language) {
    'pt' => _portugueseRegions.contains(region) ? 'pt-PT' : 'pt-BR',
    'zh' =>
      (locale.scriptCode?.toLowerCase() ??
                  (_traditionalRegions.contains(region) ? 'hant' : 'hans')) ==
              'hant'
          ? 'zh-Hant'
          : 'zh-Hans',
    _ => language,
  };
  for (final known in AppLanguage.values) {
    if (known.code == code) return known;
  }
  return null;
}

/// The first language of Color among those the device prefers, in their
/// order; English when it prefers none.
AppLanguage deviceLanguage([List<Locale>? preferred]) {
  final override = debugDeviceLanguage;
  if (override != null && preferred == null) return override;
  final locales = preferred ?? PlatformDispatcher.instance.locales;
  for (final locale in locales) {
    final language = languageFor(locale);
    if (language != null) return language;
  }
  return AppLanguage.english;
}

/// The language that [choice] gives on this device.
AppLanguage languageOf(LanguageChoice choice) =>
    choice.language ?? deviceLanguage();

/// The language of the interface: the studio sets it from the options, and
/// rebuilds what it shows when it changes.
final appLanguage = ValueNotifier<AppLanguage>(AppLanguage.french);

/// What Color says in the language of the interface.
LanguagePack get languagePack => appLanguage.value.pack;

/// [french] in the language of the interface.
String tr(String french) => languagePack.words[french] ?? french;

/// [french] in the language of the interface, its {0}, {1}… replaced by
/// [values] in their order, in every language.
String trf(String french, List<Object?> values) => tr(
  french,
).replaceAllMapped(_placeholder, (match) => '${values[int.parse(match[1]!)]}');

final _placeholder = RegExp(r'\{(\d)\}');
