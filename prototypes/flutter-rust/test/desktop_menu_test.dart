// SPDX-License-Identifier: MIT
// The menus that Color gives to the menu bar of the Mac: the same commands
// as the buttons of the studio, with the keys that a Mac expects.
import 'package:edupaint_flutter_study/desktop_menu.dart';
import 'package:edupaint_flutter_study/language.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // The entries of one menu, the members of its groups included, in order.
  List<PlatformMenuItem> entries(PlatformMenu menu) => [
    for (final item in menu.menus)
      if (item is PlatformMenuItemGroup) ...item.members else item,
  ];

  PlatformMenu menuNamed(WidgetTester tester, String label) => tester
      .widget<PlatformMenuBar>(find.byType(PlatformMenuBar))
      .menus
      .whereType<PlatformMenu>()
      .singleWhere((menu) => menu.label == label);

  testWidgets('on the Mac the Fichier menu ends with Imprimer…, on ⌘P', (
    tester,
  ) async {
    var printed = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: EduPaintDesktopMenu(
          onPrint: () => printed++,
          onNew: () {},
          hasGallery: true,
          child: const SizedBox.shrink(),
        ),
      ),
    );
    final file = entries(menuNamed(tester, 'Fichier'));
    expect(file.map((item) => item.label), [
      'Nouveau',
      'Ouvrir…',
      'Mes dessins…',
      'Enregistrer',
      'Dessiner sur une image…',
      'Enregistrer sous…',
      'Exporter PNG…',
      'Exporter SVG…',
      'Imprimer…',
    ]);
    final print = file.last;
    expect(
      print.shortcut,
      isA<SingleActivator>()
          .having((keys) => keys.trigger, 'key', LogicalKeyboardKey.keyP)
          .having((keys) => keys.meta, 'meta', isTrue)
          .having((keys) => keys.shift, 'shift', isFalse)
          .having((keys) => keys.control, 'control', isFalse),
    );
    // It stands apart from the exports, under its own separator.
    expect(
      menuNamed(tester, 'Fichier').menus.last,
      isA<PlatformMenuItemGroup>(),
    );
    print.onSelected!();
    expect(printed, 1);
    // No two commands of the menus share their keys.
    final keys = <String>{};
    for (final menu
        in tester
            .widget<PlatformMenuBar>(find.byType(PlatformMenuBar))
            .menus
            .whereType<PlatformMenu>()) {
      for (final item in entries(menu)) {
        final shortcut = item.shortcut;
        if (shortcut is SingleActivator) {
          final name =
              '${shortcut.meta}/${shortcut.shift}/${shortcut.control}/${shortcut.alt}/${shortcut.trigger.keyId}';
          expect(keys.add(name), isTrue, reason: item.label);
        }
      }
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('the menu bar speaks the language just chosen', (tester) async {
    Widget menu() => Directionality(
      textDirection: TextDirection.ltr,
      child: EduPaintDesktopMenu(
        onPrint: () {},
        onNew: () {},
        child: const SizedBox.shrink(),
      ),
    );
    await tester.pumpWidget(menu());
    expect(menuNamed(tester, 'Fichier'), isNotNull);
    appLanguage.value = AppLanguage.english;
    try {
      // The same commands offered: the menus are made again all the same.
      await tester.pumpWidget(menu());
      final file = entries(menuNamed(tester, 'File'));
      expect(file.first.label, 'New');
      expect(file.last.label, 'Print…');
    } finally {
      appLanguage.value = AppLanguage.french;
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('a studio that cannot print now greys the entry', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: EduPaintDesktopMenu(child: SizedBox.shrink()),
      ),
    );
    final print = entries(menuNamed(tester, 'Fichier'))
        .singleWhere((item) => item.label == 'Imprimer…');
    expect(print.onSelected, isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets(
    'elsewhere there is no menu bar: the buttons and the keys do it',
    (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: EduPaintDesktopMenu(
            onPrint: () {},
            child: const SizedBox.shrink(),
          ),
        ),
      );
      expect(find.byType(PlatformMenuBar), findsNothing);
      expect(defaultTargetPlatform, isNot(TargetPlatform.macOS));
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.linux,
      TargetPlatform.windows,
    }),
  );

  testWidgets('the menu bar is handed to the system after the first image, '
      'and once for changes that come together', (tester) async {
    const channel = MethodChannel('menus of the test');
    final handed = <int>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      if (call.method == 'Menu.setMenus') {
        handed.add(((call.arguments as Map)['0'] as List).length);
      }
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    final delegate = PatientMenuDelegate(channel: channel);
    List<PlatformMenuItem> menus(int count) => [
      for (var index = 0; index < count; index++)
        PlatformMenu(label: 'Menu $index', menus: const []),
    ];
    delegate.setMenus(menus(1));
    await tester.pumpWidget(const SizedBox.shrink());
    expect(handed, isEmpty);
    delegate.setMenus(menus(2));
    await tester.pump(PatientMenuDelegate.first ~/ 2);
    expect(handed, isEmpty);
    await tester.pump(PatientMenuDelegate.first);
    expect(handed, [2]);
    // Later, a moment after the last of several changes at once.
    delegate.setMenus(menus(3));
    delegate.setMenus(menus(1));
    delegate.setMenus(menus(4));
    expect(handed, [2]);
    await tester.pump(PatientMenuDelegate.later);
    expect(handed, [2, 4]);
    await tester.pump(const Duration(seconds: 2));
    expect(handed, [2, 4]);
  });
}
