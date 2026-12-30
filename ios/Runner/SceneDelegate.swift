import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    for context in connectionOptions.urlContexts {
      forwardToAppDelegate(context.url)
    }
    if let shortcutItem = connectionOptions.shortcutItem {
      forwardQuickAction(shortcutItem.type)
    }
  }

  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    super.scene(scene, openURLContexts: URLContexts)
    for context in URLContexts {
      forwardToAppDelegate(context.url)
    }
  }

  override func windowScene(
    _ windowScene: UIWindowScene,
    performActionFor shortcutItem: UIApplicationShortcutItem,
    completionHandler: @escaping (Bool) -> Void
  ) {
    forwardQuickAction(shortcutItem.type)
    completionHandler(true)
  }

  private func forwardToAppDelegate(_ url: URL) {
    if let appDelegate = UIApplication.shared.delegate as? AppDelegate {
      appDelegate.handleIncomingShareURL(url)
    }
  }

  private func forwardQuickAction(_ actionType: String) {
    if let appDelegate = UIApplication.shared.delegate as? AppDelegate {
      appDelegate.enqueueQuickAction(actionType)
    }
  }
}
