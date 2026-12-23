import UIKit

func trace(_ step: String) {
  let file = FileManager.default.temporaryDirectory.appendingPathComponent("trace.txt")
  let line = Data("\(Date().timeIntervalSince1970) natif \(step)\n".utf8)
  if let handle = try? FileHandle(forWritingTo: file) {
    handle.seekToEndOfFile(); handle.write(line); try? handle.close()
  } else { try? line.write(to: file) }
}

class AppDelegate: UIResponder, UIApplicationDelegate {}

@objc(SceneDelegate) class SceneDelegate: UIResponder, UIWindowSceneDelegate {
  var window: UIWindow?
  func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
    guard let scene = scene as? UIWindowScene else { return }
    let shown = UIWindow(windowScene: scene)
    shown.rootViewController = UIViewController()
    shown.rootViewController?.view.backgroundColor = .systemTeal
    shown.makeKeyAndVisible()
    window = shown
    trace("scene")
  }
  func sceneDidBecomeActive(_ scene: UIScene) { trace("fin") }
}

trace("main")
UIApplicationMain(CommandLine.argc, CommandLine.unsafeArgv, nil, NSStringFromClass(AppDelegate.self))
