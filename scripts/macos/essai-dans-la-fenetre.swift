// SPDX-License-Identifier: MIT
//
// Tries the application Color for Mac in its real window, as a person and
// VoiceOver would: what no test of the interface can say. Made for a machine
// of GitHub (docs/publication/github-apple.yml), where it disturbs nobody.
//
//   essai-dans-la-fenetre COLOR.APP DESSIN.edupaint DOSSIER
//
//  1. a drawing opened from the Finder comes up in Color;
//  2. the accessible tree is there, every button has a name, and it follows
//     the window made larger and smaller (docs/INCIDENT-FLUTTER-MACOS.md);
//  3. a stroke drawn is saved in the file that was opened;
//  4. Color closed, the file renamed and moved: « Mes dessins » finds it,
//     and saves it where it is now;
//  5. the end of a session (the Mac shuts down): Color asks nothing, ends,
//     and offers the drawing at its next start;
//  6. macOS wrote no report of a crash.
//
// DOSSIER receives the trees read, the pictures of the screen and
// resultat.json. The program ends with 0 when everything held.

import AppKit
import ApplicationServices

let arguments = CommandLine.arguments
guard arguments.count == 4 else {
  print("Usage : essai-dans-la-fenetre COLOR.APP DESSIN.edupaint DOSSIER")
  exit(2)
}
let application = URL(fileURLWithPath: arguments[1])
let folder = URL(fileURLWithPath: arguments[3], isDirectory: true)
let files = FileManager.default
try? files.createDirectory(at: folder, withIntermediateDirectories: true)
let began = Date()
var results: [[String: Any]] = []

func finish() -> Never {
  let failed = results.filter { !($0["ok"] as! Bool) }.count
  let report: [String: Any] = ["ok": failed == 0, "attentes": results]
  if let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]) {
    try? data.write(to: folder.appendingPathComponent("resultat.json"))
  }
  print(failed == 0 ? "Tout a tenu : \(results.count) attentes." : "\(failed) attente(s) non tenue(s).")
  exit(failed == 0 ? 0 : 1)
}

@discardableResult
func expect(_ right: Bool, _ what: String, _ detail: String = "") -> Bool {
  results.append(["ok": right, "quoi": what, "detail": detail])
  print((right ? "  ok     " : "  ÉCHEC  ") + what + (detail.isEmpty ? "" : " — " + detail))
  return right
}

/// Lets the run loop turn until `condition` holds, `seconds` at most.
@discardableResult
func wait(_ seconds: Double, for condition: () -> Bool) -> Bool {
  let end = Date(timeIntervalSinceNow: seconds)
  while Date() < end {
    if condition() { return true }
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
  }
  return condition()
}

func pause(_ seconds: Double) { wait(seconds) { false } }

func picture(_ name: String) {
  let task = Process()
  task.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
  task.arguments = ["-x", folder.appendingPathComponent(name + ".png").path]
  try? task.run()
  task.waitUntilExit()
}

// --- What VoiceOver reads ---------------------------------------------------

struct Element {
  let ax: AXUIElement
  let role: String
  let name: String
  let frame: CGRect
}

func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
  var value: AnyObject?
  return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
}

func text(_ element: AXUIElement) -> String {
  for name in [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute] {
    if let said = attribute(element, name) as? String, !said.isEmpty { return said }
  }
  return ""
}

func frame(_ element: AXUIElement) -> CGRect {
  var origin = CGPoint.zero
  var size = CGSize.zero
  if let value = attribute(element, kAXPositionAttribute) { AXValueGetValue(value as! AXValue, .cgPoint, &origin) }
  if let value = attribute(element, kAXSizeAttribute) { AXValueGetValue(value as! AXValue, .cgSize, &size) }
  return CGRect(origin: origin, size: size)
}

final class Color {
  let running: NSRunningApplication
  let ax: AXUIElement

  init(_ running: NSRunningApplication) {
    self.running = running
    ax = AXUIElementCreateApplication(running.processIdentifier)
    // What VoiceOver does when it starts: Flutter makes its tree then only.
    AXUIElementSetAttributeValue(ax, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
  }

  /// Starts Color in French, with a drawing or without.
  static func start(_ drawing: URL?) -> Color? {
    let configuration = NSWorkspace.OpenConfiguration()
    configuration.arguments = ["-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
    configuration.activates = true
    var opened: NSRunningApplication?
    var problem = ""
    let done: (NSRunningApplication?, Error?) -> Void = { application, error in
      DispatchQueue.main.async {
        opened = application
        problem = error?.localizedDescription ?? ""
      }
    }
    if let drawing = drawing {
      NSWorkspace.shared.open([drawing], withApplicationAt: application,
                              configuration: configuration, completionHandler: done)
    } else {
      NSWorkspace.shared.openApplication(at: application, configuration: configuration,
                                         completionHandler: done)
    }
    wait(60) { opened != nil || !problem.isEmpty }
    guard let found = opened else {
      expect(false, "Color démarre", problem)
      return nil
    }
    pause(4)
    return Color(found)
  }

  var window: AXUIElement? {
    (attribute(ax, kAXMainWindowAttribute) ?? (attribute(ax, kAXWindowsAttribute) as? [AXUIElement])?.first)
      .map { $0 as! AXUIElement }
  }

  func tree() -> [Element] {
    var found: [Element] = []
    func walk(_ element: AXUIElement, _ depth: Int) {
      guard depth < 60, found.count < 4000 else { return }
      found.append(Element(ax: element, role: attribute(element, kAXRoleAttribute) as? String ?? "",
                           name: text(element), frame: frame(element)))
      for child in attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? [] { walk(child, depth + 1) }
    }
    if let window = window { walk(window, 0) }
    return found
  }

  func find(_ start: String, role: String? = kAXButtonRole) -> Element? {
    tree().first { $0.name.hasPrefix(start) && (role == nil || $0.role == role) }
  }

  func press(_ start: String, within seconds: Double = 10) -> Bool {
    var button: Element?
    wait(seconds) { button = self.find(start); return button != nil }
    guard let found = button else {
      keep("introuvable-" + start.replacingOccurrences(of: " ", with: "-"))
      return false
    }
    return AXUIElementPerformAction(found.ax, kAXPressAction as CFString) == .success
  }

  func keep(_ name: String) {
    let lines = tree().map { "\($0.role)\t\(Int($0.frame.minX)),\(Int($0.frame.minY)) "
      + "\(Int($0.frame.width))×\(Int($0.frame.height))\t\($0.name)" }
    try? lines.joined(separator: "\n").write(to: folder.appendingPathComponent(name + ".txt"),
                                             atomically: true, encoding: .utf8)
    picture(name)
  }

  func size(_ width: CGFloat, _ height: CGFloat) {
    guard let window = window else { return }
    var origin = CGPoint(x: 20, y: 40)
    var size = CGSize(width: width, height: height)
    AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, AXValueCreate(.cgPoint, &origin)!)
    AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, AXValueCreate(.cgSize, &size)!)
  }

  /// A stroke in the middle of the window, drawn with the mouse.
  func draw(_ height: CGFloat) {
    guard let window = window else { return }
    let place = frame(window)
    let points = (0...20).map { step in
      CGPoint(x: place.midX - 150 + 15 * CGFloat(step),
              y: place.midY + height + 12 * sin(CGFloat(step)))
    }
    func post(_ kind: CGEventType, _ point: CGPoint) {
      CGEvent(mouseEventSource: nil, mouseType: kind, mouseCursorPosition: point, mouseButton: .left)?
        .post(tap: .cghidEventTap)
      usleep(20_000)
    }
    running.activate()
    pause(0.5)
    post(.mouseMoved, points[0])
    post(.leftMouseDown, points[0])
    points.dropFirst().forEach { post(.leftMouseDragged, $0) }
    post(.leftMouseUp, points[20])
    pause(1)
  }

  /// What « Mon dessin » says of the drawing.
  var caption: String { find("Mon dessin :")?.name ?? "" }

  /// Whether a drawing with something on it is in the studio.
  var holdsSomething: Bool {
    let said = caption
    return said.contains("élément") && !said.contains(": 0 élément")
  }

  /// « Mon dessin » closed again: a small window, as on the screen of 1024
  /// points of GitHub's Macs, opens it as a menu that has its own button.
  func closeMenu() -> Bool {
    find("Fermer le menu") != nil ? press("Fermer le menu") : press("Mon dessin")
  }

  func ends(within seconds: Double) -> Bool { wait(seconds) { self.running.isTerminated } }

  /// The request to quit that macOS sends when it shuts down.
  func endSession() -> Bool {
    let target = NSAppleEventDescriptor(processIdentifier: running.processIdentifier)
    let event = NSAppleEventDescriptor(eventClass: AEEventClass(kCoreEventClass),
                                       eventID: AEEventID(kAEQuitApplication), targetDescriptor: target,
                                       returnID: AEReturnID(kAutoGenerateReturnID),
                                       transactionID: AETransactionID(kAnyTransactionID))
    event.setAttribute(NSAppleEventDescriptor(enumCode: OSType(kAEShutDown)),
                       forKeyword: AEKeyword(kAEQuitReason))
    do {
      _ = try event.sendEvent(options: [.noReply], timeout: 10)
      return true
    } catch {
      print("  la demande de fermeture n’est pas partie : \(error)")
      return false
    }
  }
}

func modified(_ file: URL) -> Date {
  (try? files.attributesOfItem(atPath: file.path)[.modificationDate] as? Date) as? Date ?? .distantPast
}

func bytes(_ file: URL) -> Data { (try? Data(contentsOf: file)) ?? Data() }

// --- The trial --------------------------------------------------------------

guard expect(AXIsProcessTrusted(), "ce programme a le droit de lire les fenêtres") else { finish() }

let work = files.homeDirectoryForCurrentUser.appendingPathComponent("Documents/Essai de Color", isDirectory: true)
try? files.removeItem(at: work)
try! files.createDirectory(at: work, withIntermediateDirectories: true)
var drawing = work.appendingPathComponent("Essai.edupaint")
try! files.copyItem(at: URL(fileURLWithPath: arguments[2]), to: drawing)

print("1. Un dessin ouvert depuis le Finder")
guard var color = Color.start(drawing) else { finish() }
let named = wait(30) { color.holdsSomething }
expect(named, "le dessin ouvert est dans l’atelier", color.caption)
color.keep("1-ouvert")

print("2. Ce que lit VoiceOver, et la fenêtre qui change de taille")
for (step, size) in [(1280, 850), (900, 640), (1500, 900), (760, 700), (1280, 850), (680, 520), (1400, 880)]
  .enumerated() {
  color.size(CGFloat(size.0), CGFloat(size.1))
  pause(2)
  guard let window = color.window else { expect(false, "la fenêtre est là"); finish() }
  let place = frame(window)
  let tree = color.tree()
  let buttons = tree.filter { $0.role == kAXButtonRole && $0.frame.minY > place.minY + 30 }
  let nameless = buttons.filter { $0.name.isEmpty }
  let outside = buttons.filter { !place.insetBy(dx: -2, dy: -2).contains($0.frame) }
  expect(buttons.count >= 10 && nameless.isEmpty && outside.isEmpty,
         "\(Int(place.width))×\(Int(place.height)) : chaque bouton a un nom et tient dans la fenêtre",
         "\(buttons.count) boutons, \(nameless.count) sans nom, \(outside.count) dehors")
  color.keep("2-taille-\(step + 1)")
}
expect(color.press("Mon dessin") && wait(5) { color.find("Nouveau") != nil }, "« Mon dessin » s’ouvre")
expect(color.closeMenu() && wait(5) { color.find("Nouveau") == nil }, "et se referme")

print("3. Un trait, enregistré dans son fichier")
var before = bytes(drawing)
color.draw(0)
expect(color.caption.contains("non enregistr"), "le trait change le dessin", color.caption)
expect(color.press("Enregistrer") && wait(10) { bytes(drawing) != before }, "le fichier ouvert est écrit")
color.keep("3-enregistre")

print("4. Fermé, renommé, déplacé, repris")
color.running.terminate()
expect(color.ends(within: 20), "Color se ferme sans question : tout est enregistré")
let elsewhere = work.appendingPathComponent("Ailleurs", isDirectory: true)
try? files.createDirectory(at: elsewhere, withIntermediateDirectories: true)
let moved = elsewhere.appendingPathComponent("Renommé.edupaint")
try? files.moveItem(at: drawing, to: moved)
drawing = moved
before = bytes(drawing)
guard let second = Color.start(nil) else { finish() }
color = second
expect(color.press("Mon dessin", within: 30) && color.press("Mes dessins"), "« Mes dessins » s’ouvre")
pause(1.5)
color.keep("4-mes-dessins")
expect(color.press("Reprendre "), "le dessin y est")
expect(wait(10) { color.holdsSomething },
       "il revient", color.caption)
color.draw(60)
expect(color.press("Enregistrer") && wait(10) { bytes(drawing) != before },
       "il s’enregistre là où il est maintenant")
expect((try? files.contentsOfDirectory(atPath: work.path).filter { $0.hasSuffix(".edupaint") }.isEmpty) ?? false,
       "aucun second fichier à l’ancienne place")

print("5. Le Mac s’éteint")
before = bytes(drawing)
let count = color.caption
color.draw(-60)
let waiting = color.caption
expect(waiting.contains("non enregistr"), "un trait n’est pas enregistré", waiting)
expect(color.endSession(), "macOS demande de fermer, parce qu’il s’éteint")
let ended = color.ends(within: 12)
if !ended { color.keep("5-reste-ouvert") }
expect(ended, "Color se ferme sans question")
expect(bytes(drawing) == before, "le fichier n’a pas changé sans l’accord de l’enfant")
if !ended { color.running.forceTerminate(); pause(2) }
guard let third = Color.start(nil) else { finish() }
color = third
expect(color.press("Reprendre le dessin", within: 30), "au lancement suivant, le dessin est proposé")
expect(wait(10) { color.holdsSomething },
       "et il revient avec son dernier trait", "avant : \(count) ; repris : \(color.caption)")
color.keep("5-repris")
color.running.forceTerminate()

print("6. Aucun arrêt brutal")
pause(3)
let reports = files.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/DiagnosticReports")
let crashes = ((try? files.contentsOfDirectory(at: reports, includingPropertiesForKeys: nil)) ?? [])
  .filter { $0.lastPathComponent.hasPrefix("Color") && modified($0) > began }
for crash in crashes { try? files.copyItem(at: crash, to: folder.appendingPathComponent(crash.lastPathComponent)) }
expect(crashes.isEmpty, "macOS n’a écrit aucun rapport d’incident", crashes.map { $0.lastPathComponent }.joined(separator: ", "))
finish()
