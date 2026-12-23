import XCTest

final class Essai: XCTestCase {
  func test() throws {
    let app = XCUIApplication()
    app.launch()
    for name in ["photos", "ouvrir", "copier"] {
      app.buttons[name].tap()
      sleep(6)
      shot(name + "-ouvert")
      for y in [0.09, 0.075, 0.12, 0.16, 0.2] {
        if app.staticTexts["journal"].exists, app.staticTexts["journal"].label.contains("PARTI") { break }
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y))
          .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.97)),
                 withVelocity: .fast, thenHoldForDuration: 0)
        sleep(3)
      }
      shot(name + "-ferme")
      print("RESULTAT \(UIDevice.current.model) \(UIDevice.current.systemVersion) : \(app.staticTexts["journal"].label)")
      if app.staticTexts["journal"].label.contains("PARTI") == false {
        print("RESULTAT le panneau « \(name) » est resté"); app.terminate(); app.launch()
      }
    }
  }
  func shot(_ name: String) {
    let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    a.name = name; a.lifetime = .keepAlways; add(a)
  }
}
