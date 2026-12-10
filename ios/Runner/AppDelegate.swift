import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let appGroupId = "group.app.beforeclick.beforeclick"
  private let sharedKey = "SharedKey"
  private var shareChannel: FlutterMethodChannel?
  private var pendingSharedUrl: String?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    if let messenger = engineBridge.pluginRegistry.registrar(forPlugin: "BeforeClickShare")?.messenger() {
      let channel = FlutterMethodChannel(name: "beforeclick/share", binaryMessenger: messenger)
      channel.setMethodCallHandler { [weak self] call, result in
        guard let self = self else {
          result(nil)
          return
        }
        if call.method == "getInitialSharedUrl" {
          let url = self.pendingSharedUrl ?? self.consumeSharedDefaults()
          self.pendingSharedUrl = nil
          result(url)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
      self.shareChannel = channel
    }
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    if url.scheme?.lowercased().hasPrefix("sharemedia-") == true {
      handleIncomingShareURL(url)
      return true
    }
    return super.application(app, open: url, options: options)
  }

  func handleIncomingShareURL(_ url: URL) {
    guard let extracted = extractSharedUrl(from: url) ?? consumeSharedDefaults(),
          !extracted.isEmpty else {
      return
    }
    _ = consumeSharedDefaults()
    pendingSharedUrl = extracted

    DispatchQueue.main.async { [weak self] in
      guard let self = self, let channel = self.shareChannel else { return }
      channel.invokeMethod("onSharedUrl", arguments: extracted)
      self.pendingSharedUrl = nil
    }
  }

  private func extractSharedUrl(from url: URL) -> String? {
    let abs = url.absoluteString
    guard let range = abs.range(of: "dataUrl=") else { return nil }
    let encoded = String(abs[range.upperBound...])
    return encoded.removingPercentEncoding?.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private func consumeSharedDefaults() -> String? {
    guard let defaults = UserDefaults(suiteName: appGroupId),
          let items = defaults.array(forKey: sharedKey) as? [[String: Any]],
          let first = items.first,
          let path = first["path"] as? String else {
      return nil
    }
    defaults.removeObject(forKey: sharedKey)
    defaults.synchronize()
    let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? nil : trimmed
  }
}
