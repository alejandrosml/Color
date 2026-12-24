// The time that the menu bar of the Mac takes to be made, with each of the items that macOS provides.
import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
Map<String, Object?> menu(List<int> provided, bool on, int n) => {'0': [
  {'id': 1, 'label': 'Color', 'enabled': true, 'children': [
    for (var i = 0; i < n; i++) {'id': 10 + i, 'label': 'Commande $i', 'enabled': on || i > 0},
    for (final p in provided) {'id': 100 + p, 'platformProvidedMenu': p, 'enabled': true}]}]};
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ColoredBox(color: Color(0xff307eab)));
  final said = StringBuffer();
  await Future<void>.delayed(const Duration(milliseconds: 1500));
  Future<void> time(String what, List<int> p, bool on, int n) async {
    final w = Stopwatch()..start();
    try { await SystemChannels.menu.invokeMethod<void>('Menu.setMenus', menu(p, on, n)); } catch (e) { said.writeln('RESULTAT $what $e'); return; }
    said.writeln('RESULTAT menu ${what.padRight(34)} ${(w.elapsedMicroseconds / 1000).toStringAsFixed(1)} ms');
    await Future<void>.delayed(const Duration(milliseconds: 120));
  }
  final names = PlatformProvidedMenuItemType.values;
  const color = [0, 1, 7, 8, 9, 10];
  final all = [for (final t in names) if ({'about', 'quit', 'minimizeWindow', 'zoomWindow', 'toggleFullScreen', 'arrangeWindowsInFront'}.contains(t.name) && PlatformProvidedMenuItem.hasMenu(t)) t.index];
  said.writeln('RESULTAT menu types ${[for (final t in names) '${t.index}:${t.name}']} $color');
  if (Platform.environment['MENUS'] == 'tous') { for (var k = 0; k < 6; k++) { await time('tous, comme Color ($k)', all, k.isEven, 30); } }
  for (var k = 0; k < 3; k++) { await time('trente commandes, rien de fourni', [], k.isEven, 30); }
  for (final t in names) { if (!PlatformProvidedMenuItem.hasMenu(t)) continue; for (var k = 0; k < 3; k++) { await time('${t.name} ($k)', [t.index], k.isEven, 3); } }
  for (var k = 0; k < 6; k++) { await time('tous, comme Color ($k)', all, k.isEven, 30); }
  stdout.write(said); await stdout.flush(); exit(0);
}
