#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""The voice and the video of the Mac, the iPhone and the iPad (Color 1.5),
tried without a window.

What the three share is written once, in prototypes/flutter-rust/apple/. On
any system, first: both Xcode projects compile every file of that folder, and
no copy of them has come back in a launcher.

Then, on a Mac, these files are compiled as they are, against small stand-ins
for the types of Flutter, and asked what Dart asks them. The video is read
back by AVFoundation: its length, its size, the colours of its first and of
its last picture. The voice is asked whether it is there; a machine without a
loudspeaker says nothing, and that is not a failure.

  test-native-voice-film.py [FOLDER OF THE REPORT]
"""
from pathlib import Path
import json
import os
import platform
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / 'prototypes/flutter-rust'
SHARED = APP / 'apple'
# What only a shared file has a reason to name: a copy under another name
# still needs them.
OF_THE_SHARED = ['AVAssetWriter', 'AVSpeechSynthesizer', 'CGImageSourceCreate']


def read_project(path):
    """The objects of a project of Xcode: its format, the property list of
    NeXTSTEP, is read by no module of Python."""
    text = path.read_text(encoding='utf-8')
    pieces = re.findall(r'/\*.*?\*/|//[^\n]*|"(?:\\.|[^"\\])*"|[{}()=;,]|[^\s{}()=;,"]+', text, re.S)
    pieces = [piece for piece in pieces if not piece.startswith(('/*', '//'))][::-1]

    def value():
        piece = pieces.pop()
        if piece == '{':
            found = {}
            while pieces[-1] != '}':
                key = value()
                assert pieces.pop() == '=', 'a key without its value: ' + key
                assert key not in found, 'twice the same key: ' + key
                found[key] = value()
                assert pieces.pop() == ';', 'no end after ' + key
            pieces.pop()
            return found
        if piece == '(':
            found = []
            while pieces[-1] != ')':
                found.append(value())
                if pieces[-1] == ',':
                    pieces.pop()
            pieces.pop()
            return found
        assert piece not in ('}', ')', '=', ';', ','), 'out of place: ' + piece
        return piece[1:-1] if piece.startswith('"') else piece

    project = value()
    assert not pieces, 'something after the end of the project'
    return project


def compiled_files(system):
    """{target: the files that it compiles}, where Xcode looks for them."""
    folder = APP / system
    project = read_project(folder / 'Runner.xcodeproj/project.pbxproj')
    objects = project['objects']
    parents = {child: name for name, thing in objects.items() for child in thing.get('children', [])}

    def place(name):
        thing = objects[name]
        root = thing.get('sourceTree')
        if root == 'SOURCE_ROOT' or name not in parents:
            above = folder
        elif root == '<group>':
            above = place(parents[name])
        else:
            sys.exit('%s: %s is somewhere this check does not know (%s).' % (system, name, root))
        return Path(os.path.normpath(above / thing.get('path', '')))

    found = {}
    for target in objects.values():
        for name in target.get('buildPhases', []):
            if objects[name]['isa'] == 'PBXSourcesBuildPhase':
                found[target['name']] = [place(objects[built]['fileRef']) for built in objects[name]['files']]
    return found


# macOS keeps files of its own (« ._… ») beside the sources of an external disk.
wanted = sorted(path for path in SHARED.glob('*.swift') if not path.name.startswith('._'))
subjects = '|'.join(re.escape(path.stem[len('Color'):]) for path in wanted)
if not wanted:
    sys.exit('There is nothing in ' + str(SHARED))
for system in ('ios', 'macos'):
    targets = compiled_files(system)
    for path in targets['Runner']:
        # Flutter writes this one at each build, and Git does not keep it.
        if not path.is_file() and not path.name.startswith('GeneratedPluginRegistrant.'):
            sys.exit('%s: the project compiles a file that is not there: %s' % (system, path))
    if sorted(path for path in targets['Runner'] if SHARED in path.parents) != wanted:
        sys.exit('%s: Runner does not compile each file of apple/ once.' % system)
    if any(SHARED in path.parents for name in targets if name != 'Runner' for path in targets[name]):
        sys.exit('%s: a file of apple/ is compiled in another target than Runner.' % system)
    for path in sorted((APP / system / 'Runner').rglob('[!.]*.swift')):
        source = path.read_text(encoding='utf-8')
        copies = re.findall(r'\b(?:class|enum|struct|actor)\s+((?:Color|EduPaint)(?:%s))\b' % subjects, source)
        copies += [name for name in OF_THE_SHARED if name in source]
        if copies:
            sys.exit('%s: a copy of what is in apple/ is back: %s' % (path.relative_to(ROOT), ', '.join(copies)))
print('PASS both Xcode projects compile the files of apple/, and no launcher has a copy of them')
if platform.system() != 'Darwin':
    sys.exit(0)

# The part of the module of Flutter that the shared files use, with its names.
FLUTTER = r'''import Foundation

public final class FlutterMethodCall {
  public let method: String
  public let arguments: Any?
  public init(methodName: String, arguments: Any?) { method = methodName; self.arguments = arguments }
}
public typealias FlutterResult = (Any?) -> Void
public let FlutterMethodNotImplemented = NSObject()
public final class FlutterStandardTypedData {
  public let data: Data
  public init(bytes: Data) { data = bytes }
}
'''
HARNESS = r'''import AVFoundation
import FlutterMacOS
import Foundation

var count = 0
func expect(_ description: String, _ done: Bool) {
  guard done else { fatalError(description) }
  count += 1
  print("PASS \(description)")
}
let film = ColorFilm()
func ask(_ method: String, _ arguments: Any? = nil) -> Bool? {
  var answer: Any?
  var answered = false
  film.answer(FlutterMethodCall(methodName: method, arguments: arguments)) { answer = $0; answered = true }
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
  return FlutterStandardTypedData(bytes: bytes)
}
let path = CommandLine.arguments[1] + "/film.mp4"
expect("an odd size is refused", ask("begin", ["path": path, "width": 641, "height": height]) == false)
expect("nothing is added before the beginning", ask("add", ["rgba": picture(0, 0, 0), "milliseconds": 40]) == false)
expect("a film begins", ask("begin", ["path": path, "width": width, "height": height]) == true)
expect("a picture of another size is refused",
       ask("add", ["rgba": FlutterStandardTypedData(bytes: Data(count: 12)), "milliseconds": 40]) == false)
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
print("duration \(seconds) s, size \(size), colours \(colours)")
expect("it lasts what was asked", abs(seconds - 4.5) < 0.1)
expect("its size is that of the pictures", size == CGSize(width: width, height: height))
func near(_ seen: [Int], _ wanted: [Int]) -> Bool { zip(seen, wanted).allSatisfy { abs($0 - $1) <= 24 } }
expect("its colours are those of the pictures", colours.count == 3 && near(colours[0], [232, 61, 72])
  && near(colours[1], [255, 255, 255]) && near(colours[2], [77, 178, 102]))

let voice = ColorVoice()
func speak(_ method: String, _ arguments: Any? = nil) -> Bool? {
  var answer: Any?
  var answered = false
  voice.answer(FlutterMethodCall(methodName: method, arguments: arguments)) { answer = $0; answered = true }
  while !answered { RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.005)) }
  return answer as? Bool
}
let french = speak("ready", ["language": "fr-FR"]) ?? false
let english = speak("ready", ["language": "en-GB"]) ?? false
print("voices: French \(french), English \(english)")
expect("a language that is none has no voice", speak("ready", ["language": "zz-ZZ"]) == false)
expect("an empty text is refused", speak("say", ["language": "en-GB", "text": ""]) == false)
if english { expect("a sentence is taken", speak("say", ["language": "en-GB", "text": "Color"]) == true) }
_ = speak("stop")
print("\(count) checks passed")
'''

report = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / 'reports/flutter'
report.mkdir(parents=True, exist_ok=True)
log = report / 'native-voice-film-tests.log'
with tempfile.TemporaryDirectory(prefix='color-voix-film-') as folder, log.open('w') as output:
    folder = Path(folder)
    (folder / 'Flutter.swift').write_text(FLUTTER, encoding='utf-8')
    (folder / 'main.swift').write_text(HARNESS, encoding='utf-8')
    swiftc = ['xcrun', 'swiftc', '-swift-version', '5', '-O']
    done = None
    for command in (
        # The stand-ins are a module of the name of Flutter's: the shared
        # files are compiled without a change, their imports included.
        swiftc + ['-parse-as-library', '-module-name', 'FlutterMacOS', '-emit-module',
                  '-emit-module-path', folder / 'FlutterMacOS.swiftmodule',
                  '-c', folder / 'Flutter.swift', '-o', folder / 'FlutterMacOS.o'],
        swiftc + ['-module-name', 'essai', '-I', folder, *wanted, folder / 'main.swift',
                  folder / 'FlutterMacOS.o', '-o', folder / 'essai'],
        [folder / 'essai', folder],
    ):
        done = subprocess.run([str(part) for part in command], stdout=output, stderr=subprocess.STDOUT,
                              timeout=600)
        if done.returncode:
            break
print(log.read_text())
(report / 'native-voice-film-tests.json').write_text(
    json.dumps({'status': 'passed' if done.returncode == 0 else 'failed'}) + '\n')
sys.exit(done.returncode)
