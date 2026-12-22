#!/usr/bin/env python3
"""The voice and the video of the Mac (Color 1.5), tried without a window.

The two classes of MainFlutterWindow.swift are taken as they are, with small
stand-ins for the types of Flutter, and asked what Dart asks them. The video
is read back by AVFoundation: its length, its size, the colours of its first
and of its last picture. The voice is asked whether it is there; a machine
without a loudspeaker says nothing, and that is not a failure.

  test-native-voice-film.py [FOLDER OF THE REPORT]

The classes of the iPhone and of the iPad (AppDelegate.swift) must be the same
but for their names: checked here too, on any system, before anything else.
"""
from pathlib import Path
import json
import platform
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
MAC = ROOT / 'prototypes/flutter-rust/macos/Runner/MainFlutterWindow.swift'
IOS = ROOT / 'prototypes/flutter-rust/ios/Runner/AppDelegate.swift'


def taken(path, start, end):
    source = path.read_text(encoding='utf-8')
    begin = source.index(start)
    return source[begin:source.index(end, begin)]


mac = taken(MAC, '/// « Color parle »', 'class MainFlutterWindow:')
ios = taken(IOS, '/// « Color parle »', '/// What only iOS does for Color:')
same = (mac.replace('private final class', 'final class').replace('EduPaint', 'Color'))
if same.split() != ios.split():
    sys.exit('The voice or the video of the iPhone is not that of the Mac.')
print('PASS the same classes on the Mac, the iPhone and the iPad')
if platform.system() != 'Darwin':
    sys.exit(0)

HARNESS = r'''
final class FlutterMethodCall {
  let method: String
  let arguments: Any?
  init(_ method: String, _ arguments: Any?) { self.method = method; self.arguments = arguments }
}
typealias FlutterResult = (Any?) -> Void
let FlutterMethodNotImplemented = NSObject()
final class FlutterStandardTypedData {
  let data: Data
  init(_ data: Data) { self.data = data }
}
var count = 0
func expect(_ description: String, _ done: Bool) {
  guard done else { fatalError(description) }
  count += 1
  print("PASS \\(description)")
}
private let film = EduPaintFilm()
func ask(_ method: String, _ arguments: Any? = nil) -> Bool? {
  var answer: Any?
  var answered = false
  film.answer(FlutterMethodCall(method, arguments)) { answer = $0; answered = true }
  while !answered { RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.005)) }
  return answer as? Bool
}
let (width, height) = (640, 426)
func picture(_ red: UInt8, _ green: UInt8, _ blue: UInt8) -> FlutterStandardTypedData {
  var bytes = Data(count: width * height * 4)
  bytes.withUnsafeMutableBytes { raw in
    let pixels = raw.bindMemory(to: UInt8.self)
    for at in 0..<(width * height) {
      pixels[at * 4] = red; pixels[at * 4 + 1] = green
      pixels[at * 4 + 2] = blue; pixels[at * 4 + 3] = 255
    }
  }
  return FlutterStandardTypedData(bytes)
}
let path = CommandLine.arguments[1] + "/film.mp4"
expect("an odd size is refused", ask("begin", ["path": path, "width": 641, "height": height]) == false)
expect("nothing is added before the beginning", ask("add", ["rgba": picture(0, 0, 0), "milliseconds": 40]) == false)
expect("a film begins", ask("begin", ["path": path, "width": width, "height": height]) == true)
expect("a picture of another size is refused",
       ask("add", ["rgba": FlutterStandardTypedData(Data(count: 12)), "milliseconds": 40]) == false)
var taken = true
for index in 0..<50 {
  let shown = index < 25 ? picture(232, 61, 72) : picture(255, 255, 255)
  taken = taken && ask("add", ["rgba": shown, "milliseconds": 40]) == true
}
expect("fifty pictures are taken", taken)
expect("the last one stays", ask("add", ["rgba": picture(77, 178, 102), "milliseconds": 2500]) == true)
expect("the film is finished", ask("finish") == true)
expect("nothing is added afterwards", ask("add", ["rgba": picture(0, 0, 0), "milliseconds": 40]) == false)
let asset = AVURLAsset(url: URL(fileURLWithPath: path))
var ready = false
var seconds = 0.0
var size = CGSize.zero
var colours: [[Int]] = []
Task {
  seconds = (try? await asset.load(.duration).seconds) ?? 0
  if let track = try? await asset.loadTracks(withMediaType: .video).first {
    size = (try? await track.load(.naturalSize)) ?? .zero
  }
  let generator = AVAssetImageGenerator(asset: asset)
  generator.requestedTimeToleranceBefore = .zero
  generator.requestedTimeToleranceAfter = .zero
  for moment in [0.2, 1.5, 4.0] {
    guard let image = try? await generator.image(
      at: CMTime(seconds: moment, preferredTimescale: 1000)).image else { continue }
    var pixel = [UInt8](repeating: 0, count: 4)
    let context = CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
      space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
    colours.append(pixel.prefix(3).map(Int.init))
  }
  DispatchQueue.main.async { ready = true }
}
let patience = Date().addingTimeInterval(60)
while !ready && Date() < patience { RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.01)) }
expect("the film is read back", ready)
print("duration \\(seconds) s, size \\(size), colours \\(colours)")
expect("it lasts what was asked", abs(seconds - 4.5) < 0.1)
expect("its size is that of the pictures", size == CGSize(width: width, height: height))
func near(_ seen: [Int], _ wanted: [Int]) -> Bool { zip(seen, wanted).allSatisfy { abs($0 - $1) <= 24 } }
expect("its colours are those of the pictures", colours.count == 3 && near(colours[0], [232, 61, 72])
  && near(colours[1], [255, 255, 255]) && near(colours[2], [77, 178, 102]))

private let voice = EduPaintVoice()
func speak(_ method: String, _ arguments: Any? = nil) -> Bool? {
  var answer: Any?
  var answered = false
  voice.answer(FlutterMethodCall(method, arguments)) { answer = $0; answered = true }
  while !answered { RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.005)) }
  return answer as? Bool
}
let french = speak("ready", ["language": "fr-FR"]) ?? false
let english = speak("ready", ["language": "en-GB"]) ?? false
print("voices: French \\(french), English \\(english)")
expect("a language that is none has no voice", speak("ready", ["language": "zz-ZZ"]) == false)
expect("an empty text is refused", speak("say", ["language": "en-GB", "text": ""]) == false)
if english { expect("a sentence is taken", speak("say", ["language": "en-GB", "text": "Color"]) == true) }
_ = speak("stop")
print("\\(count) checks passed")
'''.replace('\\\\', '\\')

report = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / 'reports/flutter'
report.mkdir(parents=True, exist_ok=True)
log = report / 'native-voice-film-tests.log'
with tempfile.TemporaryDirectory(prefix='color-voix-film-') as folder, log.open('w') as output:
    source = Path(folder) / 'main.swift'
    source.write_text('import AVFoundation\nimport Accelerate\nimport Foundation\n\n' + mac + HARNESS)
    binary = Path(folder) / 'essai'
    done = subprocess.run(['xcrun', 'swiftc', '-swift-version', '5', '-O', str(source), '-o', str(binary)],
                          stdout=output, stderr=subprocess.STDOUT)
    if done.returncode == 0:
        done = subprocess.run([str(binary), folder], stdout=output, stderr=subprocess.STDOUT, timeout=300)
print(log.read_text())
(report / 'native-voice-film-tests.json').write_text(
    json.dumps({'status': 'passed' if done.returncode == 0 else 'failed'}) + '\n')
sys.exit(done.returncode)
