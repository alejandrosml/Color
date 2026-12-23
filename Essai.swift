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
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.02)).tap()
    sleep(1)
    for y in [0.06, 0.1, 0.14, 0.2] {
      app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y))
        .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)))
      sleep(4)
      shot("3-tire-\(y)")
      if !app.navigationBars.firstMatch.exists { break }
    }
    sleep(12)
    print("RESULTAT « Mon dessin » répond : \(drawing.isEnabled)")
    drawing.tap()
    sleep(5)
    print("RESULTAT « Ouvrir » de nouveau proposé : \(open.exists)")
    shot("4-mon-dessin-de-nouveau")
  }
  func shot(_ name: String) {
    let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    a.name = name; a.lifetime = .keepAlways; add(a)
  }
}
