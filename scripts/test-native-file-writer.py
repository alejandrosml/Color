#!/usr/bin/env python3
"""Exercise the actual Foundation writer helper without launching the app.

This checks file behavior in a temporary workspace directory. It is not an
App Sandbox / NSSavePanel grant test; that requires the signed GUI app.
"""
from pathlib import Path
from datetime import datetime, timezone
import hashlib
import json
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'prototypes/flutter-rust/macos/Runner/MainFlutterWindow.swift'
OUT = ROOT / 'build/native-file-writer-tests'
REPORT = ROOT / 'reports/flutter'
OUT.mkdir(parents=True, exist_ok=True)
REPORT.mkdir(parents=True, exist_ok=True)
(REPORT / 'native-file-writer-tests.json').write_text(json.dumps(dict(status='in_progress')) + '\n')
source = SOURCE.read_text()
# This helper alone: what follows it needs AppKit and Flutter.
start = source.index('enum EduPaintAtomicFileWriter {')
helper = source[start:source.index('\n}\n', start) + 2]
harness = r'''
let manager = FileManager.default
let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
var count = 0
func expect(_ description: String, _ body: () throws -> Bool) throws {
  guard try body() else { fatalError(description) }
  count += 1
  print("PASS \(description)")
}
func rejected(_ path: String) -> Bool {
  do { try EduPaintAtomicFileWriter.write(path: path, data: Data("REJECTED".utf8)); return false }
  catch { return true }
}
let file = directory.appendingPathComponent("dessin éphémère.edupaint")
let initial = Data("original".utf8)
try EduPaintAtomicFileWriter.write(path: file.path, data: initial)
try expect("create with Unicode path") { try Data(contentsOf: file) == initial }
let replacement = Data(repeating: 0x42, count: 16 * 1024 * 1024)
try EduPaintAtomicFileWriter.write(path: file.path, data: replacement)
try expect("replace with 16 MiB export bytes") { try Data(contentsOf: file) == replacement }
try EduPaintAtomicFileWriter.write(path: file.path, data: Data())
try expect("empty generic payload") { try Data(contentsOf: file).isEmpty }
try EduPaintAtomicFileWriter.write(path: file.path, data: initial)
let link = directory.appendingPathComponent("link.edupaint")
try manager.createSymbolicLink(at: link, withDestinationURL: file)
try expect("reject symbolic link") { rejected(link.path) }
try expect("symlink target preserved") { try Data(contentsOf: file) == initial }
let dangling = directory.appendingPathComponent("dangling.edupaint")
let missing = directory.appendingPathComponent("absent.edupaint")
try manager.createSymbolicLink(at: dangling, withDestinationURL: missing)
try expect("reject dangling symbolic link") { rejected(dangling.path) }
try expect("no dangling-link target created") { !manager.fileExists(atPath: missing.path) }
try expect("reject directory") { rejected(directory.path) }
try expect("reject relative path") { rejected("relative.edupaint") }
try expect("reject NUL path") { rejected(file.path + "\0suffix") }
try expect("report missing parent") { rejected(directory.appendingPathComponent("absent/child.edupaint").path) }
try expect("report regular-file parent") { rejected(file.appendingPathComponent("child.edupaint").path) }
try expect("original survives failed writes") { try Data(contentsOf: file) == initial }
let names = try manager.contentsOfDirectory(atPath: directory.path)
try expect("no leftover auxiliary file") { Set(names) == Set([file.lastPathComponent, link.lastPathComponent, dangling.lastPathComponent]) }
print("\(count) checks passed")
'''
test_source = OUT / 'main.swift'
test_source.write_text('import Foundation\n\n' + helper + '\n\ndo {\n' + harness + r'''
} catch {
  fputs("Native writer test failed: \(error)\n", stderr)
  exit(1)
}
''')
binary = OUT / 'native-file-writer-tests'
log = REPORT / 'native-file-writer-tests.log'
with log.open('w') as output:
    compiled = subprocess.run(['xcrun', 'swiftc', '-swift-version', '5', '-O',
                               '-module-cache-path', str(OUT / 'module-cache'),
                               str(test_source), '-o', str(binary)],
                              stdout=output, stderr=subprocess.STDOUT)
    if compiled.returncode:
        (REPORT / 'native-file-writer-tests.json').write_text(json.dumps(dict(
            status='failed', phase='compile', exit_code=compiled.returncode)) + '\n')
        raise SystemExit(f'Swift compile failed; see {log}')
    with tempfile.TemporaryDirectory(prefix='files-', dir=OUT) as files:
        result = subprocess.run([str(binary), files], stdout=output, stderr=subprocess.STDOUT)
report = dict(status='passed' if result.returncode == 0 else 'failed',
              exit_code=result.returncode,
              checked_at_utc=datetime.now(timezone.utc).isoformat(),
              helper_sha256=hashlib.sha256(helper.encode()).hexdigest(),
              source=str(SOURCE.relative_to(ROOT)),
              scope='Actual Foundation helper extracted unchanged; unsandboxed file semantics only. '
                    'Does not verify the Flutter channel or NSSavePanel sandbox grants.',
              log=str(log.relative_to(ROOT)))
(REPORT / 'native-file-writer-tests.json').write_text(json.dumps(report, indent=2) + '\n')
print(json.dumps(report, indent=2))
raise SystemExit(result.returncode)
