import 'dart:io';
import 'package:flutter/widgets.dart';

void trace(String step) => File('${Directory.systemTemp.path}/trace.txt').writeAsStringSync(
    '${DateTime.now().microsecondsSinceEpoch / 1000000} flutter $step\n', mode: FileMode.append, flush: true);

void main() {
  trace('main');
  final binding = WidgetsFlutterBinding.ensureInitialized();
  trace('binding');
  binding.waitUntilFirstFrameRasterized.then((_) => trace('fin'));
  runApp(const ColoredBox(color: Color(0xff307eab)));
}
