// SPDX-License-Identifier: MIT
// The privacy policy on the web says what « À propos » says, in every
// language of Color: the page is made of the texts of the application.
// COLOR_WRITE_PRIVACY=1 writes it again after a change of one of them.
import 'dart:io';

import 'package:edupaint_flutter_study/language.dart';
import 'package:flutter_test/flutter_test.dart';

const _style = '''
  :root { --ink:#293d4b; --paper:#fffcf0; --line:#e9c46f; }
  body { margin:0; background:var(--paper); color:var(--ink); font:17px/1.55 -apple-system, "Segoe UI", Roboto, sans-serif; }
  main { max-width:720px; margin:0 auto; padding:32px 16px 64px; }
  h1 { font-size:28px; line-height:1.25; margin:24px 0 4px; }
  .date { color:#5b6b76; margin:0 0 24px; }
  section { border-top:2px solid var(--line); margin-top:40px; padding-top:16px; scroll-margin-top:8px; }
  nav { display:flex; flex-wrap:wrap; gap:8px; }
  nav a { display:inline-flex; align-items:center; min-height:44px; padding:0 14px; box-sizing:border-box; border:1px solid var(--line); border-radius:99px; color:inherit; text-decoration:none; }
  nav a:hover, nav a:focus-visible { background:var(--line); }
  a:focus-visible { outline:2px solid currentColor; outline-offset:3px; }
  a.asml-portfolio { display:inline-flex; align-items:center; gap:.55em; min-height:36px; padding:.25em .82em; box-sizing:border-box; border:1px solid currentColor; border-radius:99px; color:inherit; text-decoration:none; font-size:.87rem; line-height:1.3; }
  a.asml-portfolio .asml-mark { font:600 .73rem/1.2 ui-monospace,monospace; letter-spacing:.06em; padding-right:.52em; border-right:1px solid currentColor; }''';

/// What the page says and the application does not: the title of the policy,
/// who publishes Color, the last paragraph, which says « here » in the
/// application, and the name of the link to the other projects.
const _page =
    <AppLanguage, ({String title, String by, String last, String all})>{
      AppLanguage.french: (
        title: 'politique de confidentialité',
        by: 'Color est publié par {0}.',
        last: 'Cette politique peut changer avec une nouvelle version de Color ; elle est toujours lisible dans l’application, dans « {0} » → « {1} », et sur cette page.',
        all: 'Tous les projets',
      ),
      AppLanguage.english: (
        title: 'privacy policy',
        by: 'Color is published by {0}.',
        last: 'This policy may change with a new version of Color; it can always be read in the app, in “{0}” → “{1}”, and on this page.',
        all: 'All projects',
      ),
      AppLanguage.spanish: (
        title: 'política de privacidad',
        by: 'Color está publicado por {0}.',
        last: 'Esta política puede cambiar con una nueva versión de Color; siempre se puede leer en la aplicación, en «{0}» → «{1}», y en esta página.',
        all: 'Todos los proyectos',
      ),
      AppLanguage.portuguese: (
        title: 'política de privacidade',
        by: 'O Color é publicado por {0}.',
        last: 'Esta política pode mudar com uma nova versão do Color; pode sempre ser lida na aplicação, em «{0}» → «{1}», e nesta página.',
        all: 'Todos os projetos',
      ),
      AppLanguage.german: (
        title: 'Datenschutzerklärung',
        by: 'Color wird von {0} veröffentlicht.',
        last: 'Diese Erklärung kann sich mit einer neuen Version von Color ändern; sie ist immer in der App unter „{0}“ → „{1}“ und auf dieser Seite zu lesen.',
        all: 'Alle Projekte',
      ),
      AppLanguage.italian: (
        title: 'informativa sulla privacy',
        by: 'Color è pubblicato da {0}.',
        last: 'Questa informativa può cambiare con una nuova versione di Color; si può sempre leggere nell’app, in “{0}” → “{1}”, e in questa pagina.',
        all: 'Tutti i progetti',
      ),
      AppLanguage.dutch: (
        title: 'privacybeleid',
        by: 'Color wordt uitgegeven door {0}.',
        last: 'Dit beleid kan veranderen met een nieuwe versie van Color; je kunt het altijd in de app lezen, bij ‘{0}’ → ‘{1}’, en op deze pagina.',
        all: 'Alle projecten',
      ),
      AppLanguage.brazilian: (
        title: 'política de privacidade',
        by: 'O Color é publicado por {0}.',
        last: 'Esta política pode mudar com uma nova versão do Color; ela sempre pode ser lida no aplicativo, em “{0}” → “{1}”, e nesta página.',
        all: 'Todos os projetos',
      ),
      AppLanguage.russian: (
        title: 'политика конфиденциальности',
        by: 'Color выпускает {0}.',
        last: 'Эта политика может измениться с новой версией Color; её всегда можно прочитать в приложении, в разделе «{0}» → «{1}», и на этой странице.',
        all: 'Все проекты',
      ),
      AppLanguage.japanese: (
        title: 'プライバシーポリシー',
        by: 'Colorの発行者：{0}。',
        last: 'このプライバシーポリシーは、Colorの新しいバージョンで変わることがあります。いつでもアプリの「{0}」→「{1}」と、このページで読めます。',
        all: 'すべてのプロジェクト',
      ),
      AppLanguage.korean: (
        title: '개인정보 처리방침',
        by: 'Color 발행인: {0}.',
        last: '이 방침은 Color의 새 버전에서 바뀔 수 있으며, 언제나 앱의 ‘{0}’ → ‘{1}’와 이 페이지에서 읽을 수 있습니다.',
        all: '모든 프로젝트',
      ),
      AppLanguage.simplifiedChinese: (
        title: '隐私政策',
        by: 'Color 由 {0} 发布。',
        last: '本政策可能会随 Color 的新版本而改变；你随时可以在应用的“{0}”→“{1}”中和本页面上读到它。',
        all: '所有项目',
      ),
      AppLanguage.traditionalChinese: (
        title: '隱私權政策',
        by: 'Color 由 {0} 發布。',
        last: '本政策可能會隨 Color 的新版本而改變；你隨時可以在應用程式的「{0}」→「{1}」中和本頁面上讀到它。',
        all: '所有專案',
      ),
    };

String _html(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

/// The first sentence of [paragraph], which says what it is about, is bold.
String _paragraph(String paragraph) {
  final end = RegExp(r'\.(?=\s|$)|。').firstMatch(paragraph)!.end;
  return '<p><strong>${_html(paragraph.substring(0, end))}</strong>'
      '${_html(paragraph.substring(end))}</p>';
}

String _section(AppLanguage language) {
  appLanguage.value = language;
  final page = _page[language]!;
  final code = language.code;
  final paragraphs = language.pack.privacyPolicy.split('\n\n');
  // The last one ends with the date of the policy, a sentence of its own.
  final last = paragraphs.removeLast();
  final date = last.substring(
    RegExp(r'[^\d][.。]\s*(?!$)').allMatches(last).last.end,
  );
  return '''
<section id="$code" lang="$code">
<a class="asml-portfolio" href="https://alejandrosml.github.io/?lang=$code#projects"><span class="asml-mark"><span aria-hidden="true">↖ </span>ASML</span><span>${page.all}</span></a>
<h1>Color — ${page.title}</h1>
<p class="date">${_html(date)}${date.endsWith('。') ? '' : ' '}${page.by.replaceFirst('{0}', 'Alejandro San Martin Lamas')}</p>
${paragraphs.map(_paragraph).join('\n')}
<p>${page.last.replaceFirst('{0}', tr('À propos')).replaceFirst('{1}', tr('Confidentialité'))}</p>
</section>''';
}

String _whole() =>
    '''
<!doctype html>
<html lang="fr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="author" content="Alejandro San Martin Lamas — https://github.com/alejandrosml">
<title>Color — Confidentialité · Privacy</title>
<style>
$_style
</style>
</head>
<body>
<main>
<nav aria-label="Langues · Languages">
${[for (final LanguageChoice(:language) in LanguageChoice.values)
      if (language != null) '<a href="#${language.code}" lang="${language.code}" hreflang="${language.code}">${language.ownName}</a>'].join('\n')}
</nav>
${[for (final LanguageChoice(:language) in LanguageChoice.values)
      if (language != null) _section(language)].join('\n')}
</main>
</body>
</html>
''';

void main() {
  test('the page on the web has the policy of the application', () {
    addTearDown(() => appLanguage.value = AppLanguage.french);
    // Here, then in the public repository of the code.
    final page = [
      File('../../docs/publication/confidentialite.html'),
      File('../../docs/confidentialite.html'),
    ].where((file) => file.existsSync()).firstOrNull;
    if (page == null) return markTestSkipped('the page is not in this copy');
    expect(_page.keys.toSet(), AppLanguage.values.toSet());
    final whole = _whole();
    if (Platform.environment['COLOR_WRITE_PRIVACY'] == '1') {
      page.writeAsStringSync(whole);
    }
    expect(page.readAsStringSync(), whole);
  });
}
