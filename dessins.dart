// The time of the first frame that uses each kind of drawing, right after the start, then again.
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

final said = StringBuffer();
final rect = const Rect.fromLTWH(80, 80, 400, 300);
Path star() => Path()..moveTo(100, 100)..quadraticBezierTo(300, 50, 480, 200)..cubicTo(400, 400, 200, 350, 120, 300)..close();
ui.Image? kept;
ui.Image image(double r) {
  final rec = ui.PictureRecorder(); final c = Canvas(rec);
  c.drawPath(star(), Paint()..color = const Color(0xff3370d1)..isAntiAlias = true);
  final p = rec.endRecording(); final i = p.toImageSync((600 * r).ceil(), (450 * r).ceil()); p.dispose(); return i;
}
final Map<String, void Function(Canvas)> kinds = {
  'fond uni': (c) => c.drawRect(rect, Paint()..color = const Color(0xffeebf4e)),
  'fond uni encore': (c) => c.drawRect(rect.inflate(9), Paint()..color = const Color(0xffeebf4e)),
  'rectangle arrondi': (c) => c.drawRRect(RRect.fromRectXY(rect, 20, 20), Paint()..color = const Color(0xff3370d1)),
  'cercle': (c) => c.drawCircle(rect.center, 90, Paint()..color = const Color(0xff3370d1)),
  'contour plein': (c) => c.drawPath(star(), Paint()..color = const Color(0xff3370d1)),
  'contour trait': (c) => c.drawPath(star(), Paint()..color = const Color(0xff3370d1)..style = PaintingStyle.stroke..strokeWidth = 5),
  'decoupe': (c) { c.save(); c.clipPath(star()); c.drawRect(rect, Paint()..color = const Color(0xff117755)); c.restore(); },
  'decoupe arrondie': (c) { c.save(); c.clipRRect(RRect.fromRectXY(rect, 30, 30)); c.drawRect(rect, Paint()..color = const Color(0xff117755)); c.restore(); },
  'texte': (c) { final p = TextPainter(text: const TextSpan(text: 'Bonjour', style: TextStyle(fontSize: 30, color: Color(0xff222222))), textDirection: TextDirection.ltr)..layout(); p.paint(c, const Offset(100, 100)); },
  'degrade droit': (c) => c.drawPath(star(), Paint()..shader = ui.Gradient.linear(rect.topLeft, rect.bottomRight, const [Color(0xffff0000), Color(0xff00ff00), Color(0xff0000ff)], const [0, .3, 1])),
  'degrade rond': (c) => c.drawPath(star(), Paint()..shader = ui.Gradient.radial(rect.center, 200, const [Color(0xffff0000), Color(0xff00ff00), Color(0xff0000ff)], const [0, .3, 1])),
  'degrade foyer': (c) => c.drawPath(star(), Paint()..shader = ui.Gradient.radial(rect.center, 200, const [Color(0xffff0000), Color(0xff00ff00), Color(0xff0000ff)], const [0, .3, 1], TileMode.clamp, null, rect.center.translate(30, 10), 0)),
  'ombre de boite': (c) => c.drawRRect(RRect.fromRectXY(rect, 20, 20), Paint()..color = const Color(0x55000000)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14)),
  'ombre de feuille': (c) => c.drawShadow(Path()..addRect(rect), const Color(0x55000000), 5, true),
  'calque': (c) { c.saveLayer(rect, Paint()..color = const Color(0x80000000)); c.drawPath(star(), Paint()..color = const Color(0xff3370d1)); c.restore(); },
  'image cuite': (c) { kept?.dispose(); kept = image(1); c.drawImageRect(kept!, const Rect.fromLTWH(0, 0, 600, 450), rect, Paint()..filterQuality = FilterQuality.medium); },
  'image deja cuite': (c) => c.drawImageRect(kept!, const Rect.fromLTWH(0, 0, 600, 450), rect, Paint()..filterQuality = FilterQuality.medium),
  'image nette': (c) => c.drawImage(kept!, const Offset(20, 20), Paint()..filterQuality = FilterQuality.none),
  'dix images cuites': (c) { for (var i = 0; i < 10; i++) { final x = image(.3); c.drawImage(x, Offset(i * 20, 20), Paint()); x.dispose(); } },
};
class P extends CustomPainter {
  P(this.k); final int k;
  @override void paint(Canvas c, Size s) { c.drawRect(Offset.zero & s, Paint()..color = Color(0xfff0f0f0 - k)); if (k >= 0) kinds.values.elementAt(k)(c); }
  @override bool shouldRepaint(P old) => old.k != k;
}
class App extends StatefulWidget { const App({super.key}); @override State<App> createState() => AppState(); }
class AppState extends State<App> {
  var k = -1;
  final times = <int, ui.FrameTiming>{};
  @override void initState() { super.initState();
    SchedulerBinding.instance.addTimingsCallback((t) { for (final x in t) { times[x.frameNumber] = x; } });
    go(); }
  Future<void> go() async {
    await SchedulerBinding.instance.endOfFrame;
    final plan = <int, String>{}; final clock = Stopwatch()..start();
    for (var turn = 0; turn < 3; turn++) {
      for (var i = 0; i < kinds.length; i++) {
        setState(() => k = i);
        await SchedulerBinding.instance.endOfFrame;
        plan[ui.PlatformDispatcher.instance.frameData.frameNumber] = 'tour $turn ${kinds.keys.elementAt(i).padRight(20)}';
        if (turn > 0) await Future<void>.delayed(const Duration(milliseconds: 60));
      }
      await Future<void>.delayed(const Duration(seconds: 4));
    }
    final first = times.keys.reduce((a, b) => a < b ? a : b);
    double ms(ui.FrameTiming t, ui.FramePhase a, ui.FramePhase b) => (t.timestampInMicroseconds(b) - t.timestampInMicroseconds(a)) / 1000;
    said.writeln('RESULTAT premiere image, dessin ${ms(times[first]!, ui.FramePhase.rasterStart, ui.FramePhase.rasterFinish).toStringAsFixed(1)} ms');
    plan.forEach((n, what) { final t = times[n]; if (t == null) { said.writeln('RESULTAT $what ?'); return; }
      said.writeln('RESULTAT $what attente ${ms(t, ui.FramePhase.buildFinish, ui.FramePhase.rasterStart).toStringAsFixed(1).padLeft(7)}  dessin ${ms(t, ui.FramePhase.rasterStart, ui.FramePhase.rasterFinish).toStringAsFixed(1).padLeft(7)} ms  montre a ${(ms(times[first]!, ui.FramePhase.buildStart, ui.FramePhase.buildStart) + (t.timestampInMicroseconds(ui.FramePhase.rasterFinish) - times[first]!.timestampInMicroseconds(ui.FramePhase.buildStart)) / 1000).toStringAsFixed(0)}'); });
    stdout.write(said); await stdout.flush(); exit(0);
  }
  @override Widget build(BuildContext context) => CustomPaint(painter: P(k), size: Size.infinite);
}
void main() => runApp(const Directionality(textDirection: TextDirection.ltr, child: App()));
