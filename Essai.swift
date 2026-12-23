import XCTest

final class Essai: XCTestCase {
  func testPhotos() { glisser("photos") }
  func testOuvrir() { glisser("ouvrir") }
  func testCopier() { glisser("copier") }
  func glisser(_ name: String) {
    continueAfterFailure = true
    let app = XCUIApplication()
    app.launch()
    app.buttons[name].tap()
    sleep(8)
    shot(name + "-ouvert")
    for y in [0.09, 0.075, 0.13] {
      if app.buttons[name].isHittable { break }
      app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y))
        .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.97)))
      sleep(4)
    }
    shot(name + "-ferme")
    sleep(4)
  }
  func shot(_ name: String) {
    let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    a.name = name; a.lifetime = .keepAlways; add(a)
  }
}
