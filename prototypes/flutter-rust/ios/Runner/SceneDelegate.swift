// SPDX-License-Identifier: MIT
import Flutter
import UIKit

/// The window of Color. A drawing touched in Files, or received by AirDrop or
/// in a message, comes here: with the window when it opens Color, on its own
/// when Color is there already.
class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    ColorOpenRequests.shared.take(connectionOptions.urlContexts.map { $0.url })
  }

  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    super.scene(scene, openURLContexts: URLContexts)
    ColorOpenRequests.shared.take(URLContexts.map { $0.url })
  }
}
