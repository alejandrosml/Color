"""Puts marks of time in a copy of Color, to see where its start goes.
   tracer.py FOLDER_OF_THE_FLUTTER_APPLICATION"""
import sys
from pathlib import Path
app = Path(sys.argv[1]) / 'lib'
(app / 'mark.dart').write_text(r'''
import 'dart:io';
import 'dart:ui';
import 'package:flutter/scheduler.dart';

final _marks = <String>[];
var _frames = 0, _ready = false, _done = false;
final since = Stopwatch()..start();
final _zero = DateTime.now().microsecondsSinceEpoch;
void mark(String name) => _marks.add('${_zero + since.elapsedMicroseconds} $name');

/// The first frames, and the end: the studio ready, and a frame that shows it.
void watchFrames() => SchedulerBinding.instance.addTimingsCallback((timings) {
  for (final t in timings) {
    if (_done) return;
    if (_frames < 12) {
      final wall = t.timestampInMicroseconds(FramePhase.rasterFinishWallTime);
      final end = t.timestampInMicroseconds(FramePhase.rasterFinish);
      for (final (phase, name) in const [
        (FramePhase.buildStart, 'build'), (FramePhase.buildFinish, 'built'),
        (FramePhase.rasterStart, 'raster'), (FramePhase.rasterFinish, 'shown')]) {
        _marks.add('${wall - end + t.timestampInMicroseconds(phase)} frame$_frames.$name');
      }
    }
    _frames++;
    _write();
  }
});
/// What the end waits for: a photograph being taken.
Future<void> Function()? beforeExit;
void ready() { mark('ready'); _ready = true; }
void _write() {
  if (!_ready || _frames < 3) return;
  _done = true;
  final path = Platform.environment['COLOR_MARKS'];
  final said = '${_marks.map((m) => 'MARK $m').join('\n')}\nMARK 0 end\n';
  if (path != null) File(path).writeAsStringSync(said, flush: true);
  stdout.write(said);
  stdout.flush().whenComplete(() async { await beforeExit?.call(); if (Platform.environment['COLOR_MARKS_EXIT'] != null) exit(0); });
}
''')
def change(name, pairs):
    file = app / name; text = file.read_text(encoding='utf-8')
    for old, new in pairs:
        assert text.count(old) >= 1, (name, old)
        text = text.replace(old, new, 1)
    file.write_text(text, encoding='utf-8')
main = (app / 'main.dart').read_text(encoding='utf-8')
body = [('  WidgetsFlutterBinding.ensureInitialized();\n', "  mark('main');\n  WidgetsFlutterBinding.ensureInitialized();\n  mark('binding');\n  watchFrames();\n"),
        ("import 'dart:math' as math;", "import 'dart:math' as math;\nimport 'mark.dart';")]
for old, name in (('  await prepareTouchScreen();\n', 'touch'), ('  final options = await StudioOptionsStore.open();\n', 'options'),
                  ('  wornUniverse = universe;\n', 'universe'), ('  final kept = await KeptColours.open();\n', 'colours'),
                  ('  final stamps = await OwnStamps.open();\n', 'stamps')):
    if old in main: body.append((old, old + "  mark('%s');\n" % name))
switches = '''  final off = (Platform.environment['COLOR_X'] ?? '').split(',');
  if (off.contains('nobake')) debugBakePictures = false;
  if (off.contains('nosheet')) SheetImages.debugPaintWithoutImages = true;
  if (off.contains('noshadow')) debugNoShadow = true;
  if (off.contains('nodecor')) debugNoDecor = true;
'''
if len(sys.argv) > 2:  # the switches of the trial
    body.append(("  watchForErrors();\n", "  watchForErrors();\n" + switches))
    body.append(("import 'mark.dart';", "import 'mark.dart';\nimport 'baked_pictures.dart';"))
    change('sheet_images.dart', [('ui.Image rasterizeSheet(', 'bool debugNoShadow = false;\nui.Image rasterizeSheet('),
        ("  canvas.drawShadow(Path()..addRect(rect), sheetShadow, 5, true);", "  if (!debugNoShadow) canvas.drawShadow(Path()..addRect(rect), sheetShadow, 5, true);")])
    change('decor_view.dart', [('  State<DecorView> createState() => _DecorViewState();\n}\n', '  State<DecorView> createState() => _DecorViewState();\n}\n\nbool debugNoDecor = false;\n'),
        ('        if (mounted) setState(() => _shown = true);', '        if (mounted && !debugNoDecor) setState(() => _shown = true);')])
if (app / 'studio_photo.dart').exists():
    body.append(("  watchForErrors();\n", "  watchForErrors();\n  beforeExit = () => StudioPhoto.taken;\n"))
change('main.dart', body)
if "mark('" not in (app / 'studio_documents.dart').read_text(encoding='utf-8'):
    change('studio_documents.dart', [('  Future<void> _initializeRecovery() async {\n', "  Future<void> _initializeRecovery() async {\n    mark('recovery');\n"),
        ('        setState(() {\n          _busy = false;\n        });\n', "        setState(() {\n          _busy = false;\n        });\n        ready();\n")])
    text = (app / 'studio_documents.dart').read_text(encoding='utf-8')
    if '  void _startReady(' in text:
        change('studio_documents.dart', [('      if (!mounted) return;\n      _listenToSystem();\n', '      if (!mounted) return;\n      ready();\n      _listenToSystem();\n')])
if "mark('document" not in (app / 'studio_core.dart').read_text(encoding='utf-8'):
    change('studio_core.dart', [('      _document = RustDocument();\n', "      mark('initState');\n      _document = RustDocument();\n      mark('document');\n")])

# On the Mac, the steps before Dart as well.
swift = Path(sys.argv[1]) / 'macos/Runner/MainFlutterWindow.swift'
if swift.exists():
    text = swift.read_text(encoding='utf-8')
    if 'func colorMark' not in text and 'let flutterViewController = FlutterViewController()' in text:
        text += '\nfunc colorMark(_ name: String) {\n  fputs("MARK \\(Int(Date().timeIntervalSince1970 * 1_000_000)) \\(name)\\n", stderr)\n}\n'
        text = text.replace('    let flutterViewController = FlutterViewController()\n', '    colorMark("nib")\n    let flutterViewController = FlutterViewController()\n    colorMark("controller")\n', 1)
        text = text.replace('    self.minSize = NSSize(width: 680, height: 520)\n', '    colorMark("frame")\n    self.minSize = NSSize(width: 680, height: 520)\n', 1)
        text = text.replace('    super.awakeFromNib()\n', '    colorMark("channels")\n    super.awakeFromNib()\n', 1)
        swift.write_text(text, encoding='utf-8')
