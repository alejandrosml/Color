import XCTest

/// Color itself, on an iPad: « Mon dessin », « Ouvrir », the panel pulled down
/// with a finger, then « Mon dessin » again.
final class Essai: XCTestCase {
  func testOuvrir() {
    let app = XCUIApplication(bundleIdentifier: "fr.aisml.color")
    app.launchArguments = ["-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
    app.launch()
    sleep(20)
    let drawing = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Mon dessin'")).firstMatch
    guard drawing.waitForExistence(timeout: 90) else {
      print("RESULTAT bouton « Mon dessin » introuvable"); print(app.debugDescription); shot("rien"); return
    }
    drawing.tap()
    sleep(5)
    shot("1-panneau-mon-dessin")
    let open = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Ouvrir'")).firstMatch
    if !open.waitForExistence(timeout: 20) { drawing.tap() }
    guard open.waitForExistence(timeout: 30) else {
      print("RESULTAT bouton « Ouvrir » introuvable"); print(app.debugDescription); return
    }
    open.tap()
    sleep(15)
    shot("2-panneau-du-systeme")
    sleep(15)
    let pad = UIDevice.current.userInterfaceIdiom == .pad
    let starts: [(Double, Double)] = pad
      ? [(0.25, 0.281), (0.62, 0.281), (0.5, 0.266), (0.75, 0.275)]
      : [(0.5, 0.06), (0.5, 0.1), (0.5, 0.03), (0.5, 0.15)]
    print("RESULTAT panneau ouvert : \(app.staticTexts["Récents"].firstMatch.exists || app.staticTexts["Rien de récent"].exists)")
    for (index, (x, y)) in starts.enumerated() {
      let from = app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y))
      let to = app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.98))
      from.press(forDuration: 0.05, thenDragTo: to, withVelocity: index % 2 == 0 ? .slow : .fast, thenHoldForDuration: 0)
      sleep(6)
      shot("3-tire-\(index)")
      if !app.staticTexts["Rien de récent"].exists && !app.staticTexts["Récents"].firstMatch.exists {
        print("RESULTAT panneau fermé par le geste \(index)"); break
      }
    }
    sleep(12)
    print("RESULTAT « Mon dessin » répond : \(drawing.isEnabled)")
    if drawing.isHittable { drawing.tap() } else { print("RESULTAT « Mon dessin » ne se touche pas") }
    sleep(5)
    print("RESULTAT « Ouvrir » de nouveau proposé : \(open.exists)")
    shot("4-mon-dessin-de-nouveau")
  }
  func shot(_ name: String) {
    let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    a.name = name; a.lifetime = .keepAlways; add(a)
  }
}
