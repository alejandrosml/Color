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
    guard open.waitForExistence(timeout: 30) else {
      print("RESULTAT bouton « Ouvrir » introuvable"); print(app.debugDescription); return
    }
    open.tap()
    sleep(15)
    shot("2-panneau-du-systeme")
    sleep(15)
    for (x, y) in [(0.62, 0.281), (0.5, 0.264), (0.7, 0.27), (0.62, 0.3)] {
      app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y))
        .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.98)))
      sleep(5)
      shot("3-tire-\(y)")
      if app.staticTexts["Rien de récent"].exists == false { print("RESULTAT panneau fermé par le geste de \(y)"); break }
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
