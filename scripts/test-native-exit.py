#!/usr/bin/env python3
"""Test the actual AppDelegate exit state machine with simulated public peers.

No application or window is launched. Flutter/AppKit integration is checked
separately by the app build and GUI recipe.
"""
from datetime import datetime, timezone
from pathlib import Path
import hashlib
import json
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'prototypes/flutter-rust/macos/Runner/AppDelegate.swift'
# A folder of its own when it is named; the sources then receive nothing.
OUT = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else ROOT / 'build/native-exit-tests'
REPORT = OUT if len(sys.argv) > 1 else ROOT / 'reports/flutter'
OUT.mkdir(parents=True, exist_ok=True)
REPORT.mkdir(parents=True, exist_ok=True)
source = SOURCE.read_text()
delegate = source[source.index('class AppDelegate: FlutterAppDelegate {'):]
peers = r'''
import Foundation
import CoreServices
class NSApplication {
  enum TerminateReply { case terminateNow, terminateCancel, terminateLater }
  static let shared = NSApplication()
  var terminateCalls = 0
  var laterReplies: [Bool] = []
  func terminate(_ sender: Any?) { terminateCalls += 1 }
  func reply(toApplicationShouldTerminate answer: Bool) { laterReplies.append(answer) }
}
/// The request to quit in progress, as macOS gives it: with the reason of
/// the end of a session, or with none.
class NSAppleEventManager {
  static let one = NSAppleEventManager()
  static func shared() -> NSAppleEventManager { one }
  var currentAppleEvent: NSAppleEventDescriptor?
  func quits(because reason: Int?) {
    let event = NSAppleEventDescriptor(eventClass: AEEventClass(kCoreEventClass),
                                       eventID: AEEventID(kAEQuitApplication),
                                       targetDescriptor: nil,
                                       returnID: AEReturnID(kAutoGenerateReturnID),
                                       transactionID: AETransactionID(kAnyTransactionID))
    if let reason = reason {
      event.setAttribute(NSAppleEventDescriptor(enumCode: OSType(reason)),
                         forKeyword: AEKeyword(kAEQuitReason))
    }
    currentAppleEvent = event
  }
}
class MainFlutterWindow {
  var requests = 0
  var completion: ((Bool) -> Void)?
  func requestExitDecision(_ completion: @escaping (Bool) -> Void) {
    requests += 1
    self.completion = completion
  }
  var keeps = 0
  var kept: (() -> Void)?
  func keepForNextStart(_ done: @escaping () -> Void) {
    keeps += 1
    kept = done
  }
  var opened: [URL] = []
  func openDrawings(_ urls: [URL]) { opened += urls }
  func reply(_ answer: Bool) {
    let callback = completion
    completion = nil
    callback?(answer)
  }
}
class FlutterAppDelegate {
  var mainFlutterWindow: AnyObject?
  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply { .terminateNow }
  func application(_ application: NSApplication, open urls: [URL]) {}
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
  func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { false }
}
'''
checks = r'''
var passed = 0
func check(_ name: String, _ value: @autoclosure () -> Bool) {
  guard value() else { print("FAIL \(name)"); exit(1) }
  passed += 1
  print("PASS \(name)")
}
let owner = AppDelegate()
let app = NSApplication.shared
check("before window registration cancels", owner.applicationShouldTerminate(app) == .terminateCancel)
let window = MainFlutterWindow()
owner.mainFlutterWindow = window
check("first request keeps application alive", owner.applicationShouldTerminate(app) == .terminateCancel)
check("one Dart decision requested", window.requests == 1)
var allCancelled = true
for _ in 0..<100 {
  allCancelled = allCancelled && owner.applicationShouldTerminate(app) == .terminateCancel
}
check("100 repeated requests remain cancelled while pending", allCancelled)
check("repeated requests do not duplicate Dart confirmation", window.requests == 1)
window.reply(false)
check("cancellation never terminates", app.terminateCalls == 0)
check("a later request can ask again", owner.applicationShouldTerminate(app) == .terminateCancel)
check("later request obtains a new decision", window.requests == 2)
window.reply(true)
check("approved callback defers termination out of native action", app.terminateCalls == 0)
check("only an approved decision permits termination", owner.applicationShouldTerminate(app) == .terminateNow)
RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.02))
check("approved decision schedules exactly one terminate call", app.terminateCalls == 1)
check("approved repeat does not ask Dart again", window.requests == 2)

// The Mac shuts down, restarts, or closes the session (Color 1.5).
let events = NSAppleEventManager.shared()
for reason in [kAEShutDown, kAERestart, kAEReallyLogOut] {
  let ending = AppDelegate()
  let shown = MainFlutterWindow()
  ending.mainFlutterWindow = shown
  app.laterReplies = []
  events.quits(because: Int(reason))
  check("the end of a session waits for the drawing", ending.applicationShouldTerminate(app) == .terminateLater)
  check("a second request still waits", ending.applicationShouldTerminate(app) == .terminateLater)
  check("the drawing is asked to be kept once, and nothing is asked of the child",
        shown.keeps == 1 && shown.requests == 0)
  check("nothing is answered before the drawing is kept", app.laterReplies.isEmpty)
  shown.kept?()
  check("macOS goes on once the drawing is kept", app.laterReplies == [true])
  shown.kept?()
  check("macOS is answered once", app.laterReplies == [true])
  check("Color may end then", ending.applicationShouldTerminate(app) == .terminateNow)
}
let silent = AppDelegate()
let mute = MainFlutterWindow()
silent.mainFlutterWindow = mute
app.laterReplies = []
events.quits(because: Int(kAEShutDown))
check("a silent studio is waited for", silent.applicationShouldTerminate(app) == .terminateLater)
RunLoop.current.run(until: Date(timeIntervalSinceNow: 5.4))
check("and does not keep a Mac from shutting down", app.laterReplies == [true])
let early = AppDelegate()
check("a Mac that shuts down before the window is there is not held", early.applicationShouldTerminate(app) == .terminateNow)
let person = AppDelegate()
let asked = MainFlutterWindow()
person.mainFlutterWindow = asked
events.quits(because: nil)
check("a person who quits is asked", person.applicationShouldTerminate(app) == .terminateCancel && asked.requests == 1)
person.application(app, open: [URL(fileURLWithPath: "/tmp/Maison.color")])
check("a drawing opened from the Finder goes to the window", asked.opened.count == 1)
print("\(passed) checks passed")
'''
test_source = OUT / 'main.swift'
test_source.write_text(peers + '\n' + delegate + '\n' + checks)
binary = OUT / 'native-exit-tests'
log = REPORT / 'native-exit-state-tests.log'
result_path = REPORT / 'native-exit-state-tests.json'
result_path.write_text(json.dumps(dict(status='in_progress')) + '\n')
with log.open('w') as output:
    result = subprocess.run(['xcrun', 'swiftc', '-swift-version', '5', '-O',
                             '-module-cache-path', str(OUT / 'module-cache'),
                             str(test_source), '-o', str(binary)],
                            stdout=output, stderr=subprocess.STDOUT)
    phase = 'compile'
    if result.returncode == 0:
        result = subprocess.run([str(binary)], stdout=output, stderr=subprocess.STDOUT)
        phase = 'execute'
report = dict(status='passed' if result.returncode == 0 else 'failed',
              phase=phase, exit_code=result.returncode,
              checked_at_utc=datetime.now(timezone.utc).isoformat(),
              app_delegate_sha256=hashlib.sha256(delegate.encode()).hexdigest(),
              source=str(SOURCE.relative_to(ROOT)),
              scope='Actual AppDelegate class extracted unchanged; simulated public AppKit/Flutter peers. '
                    'No GUI, channel transport or system termination integration claim.',
              log=log.name)
result_path.write_text(json.dumps(report, indent=2) + '\n')
print(json.dumps(report, indent=2))
raise SystemExit(result.returncode)
