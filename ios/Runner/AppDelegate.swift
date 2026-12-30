import AVFoundation
import Flutter
import StoreKit
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let appGroupId = "group.app.linksniff.linksniff"
  private let sharedKey = "SharedKey"
  private let tipProductIds = ["linksniff_tip_coffee", "linksniff_tip_lunch"]
  private let proPersonalProductId = "com.app.linksniff.pro.personal"
  private let proFamilyProductId = "com.app.linksniff.pro.family"
  private var proProductIds: [String] { [proPersonalProductId, proFamilyProductId] }
  private let isProEntitledKey = "isProEntitled"
  private let proPlanIdKey = "proPlanId"
  private var shareChannel: FlutterMethodChannel?
  private var qrChannel: FlutterMethodChannel?
  private var tipsChannel: FlutterMethodChannel?
  private var pendingSharedUrl: String?
  private var pendingQuickAction: String?

  private static func currentYearMonth() -> String {
    let formatter = DateFormatter()
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone.current
    formatter.dateFormat = "yyyy-MM"
    return formatter.string(from: Date())
  }

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func application(
    _ application: UIApplication,
    performActionFor shortcutItem: UIApplicationShortcutItem,
    completionHandler: @escaping (Bool) -> Void
  ) {
    enqueueQuickAction(shortcutItem.type)
    completionHandler(true)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    if let messenger = engineBridge.pluginRegistry.registrar(forPlugin: "LinkSniffShare")?.messenger() {
      let channel = FlutterMethodChannel(name: "linksniff/share", binaryMessenger: messenger)
      channel.setMethodCallHandler { [weak self] call, result in
        guard let self = self else {
          result(nil)
          return
        }
        if call.method == "getInitialSharedUrl" {
          let url = self.pendingSharedUrl ?? self.consumeShortcutUrl() ?? self.consumeSharedDefaults()
          self.pendingSharedUrl = nil
          result(url)
        } else if call.method == "getInitialQuickAction" {
          let action = self.pendingQuickAction
          self.pendingQuickAction = nil
          result(action)
        } else if call.method == "shareApp" {
          let args = call.arguments as? [String: Any]
          let customText = args?["text"] as? String
          let customUrl = args?["url"] as? String
          self.presentShareSheet(customText: customText, customUrl: customUrl, result: result)
        } else if call.method == "openShareSheetGuide" {
          let args = call.arguments as? [String: Any]
          let urlString = args?["url"] as? String
          self.presentShareSheetGuide(urlString: urlString, result: result)
        } else if call.method == "getClipboardText" {
          let pasteboard = UIPasteboard.general
          var parts: [String] = []
          if let s = pasteboard.string, !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            parts.append(s)
          } else if let list = pasteboard.strings, !list.isEmpty {
            parts.append(contentsOf: list)
          }
          if let urlStr = pasteboard.url?.absoluteString, !urlStr.isEmpty {
            parts.append(urlStr)
          } else if let urls = pasteboard.urls, let first = urls.first?.absoluteString, !first.isEmpty {
            parts.append(first)
          }
          let combined = parts.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
          result(combined.isEmpty ? nil : combined)
        } else if call.method == "hasClipboardUrl" {
          if #available(iOS 14.0, *) {
            UIPasteboard.general.detectPatterns(for: [.probableWebURL]) { detection in
              DispatchQueue.main.async {
                switch detection {
                case .success(let patterns):
                  result(patterns.contains(.probableWebURL))
                case .failure:
                  result(false)
                }
              }
            }
          } else {
            result(UIPasteboard.general.hasURLs)
          }
        } else if call.method == "getShareSheetPinned" {
          result(UserDefaults.standard.bool(forKey: "shareSheetPinned"))
        } else if call.method == "setShareSheetPinned" {
          let pinned = call.arguments as? Bool ?? false
          UserDefaults.standard.set(pinned, forKey: "shareSheetPinned")
          result(nil)
        } else if call.method == "getHasUsedShareSheet" {
          result(UserDefaults.standard.bool(forKey: "hasUsedShareSheet"))
        } else if call.method == "setHasUsedShareSheet" {
          let used = call.arguments as? Bool ?? false
          UserDefaults.standard.set(used, forKey: "hasUsedShareSheet")
          result(nil)
        } else if call.method == "getPinBannerDismissed" {
          result(UserDefaults.standard.bool(forKey: "pinBannerDismissed"))
        } else if call.method == "setPinBannerDismissed" {
          let dismissed = call.arguments as? Bool ?? false
          UserDefaults.standard.set(dismissed, forKey: "pinBannerDismissed")
          result(nil)
        } else if call.method == "getHasSeenOnboarding" {
          result(UserDefaults.standard.bool(forKey: "hasSeenOnboarding"))
        } else if call.method == "setHasSeenOnboarding" {
          let seen = call.arguments as? Bool ?? false
          UserDefaults.standard.set(seen, forKey: "hasSeenOnboarding")
          result(nil)
        } else if call.method == "getOnlineCheckEnabled" {
          let enabled = UserDefaults.standard.object(forKey: "onlineCheckEnabled") as? Bool ?? true
          result(enabled)
        } else if call.method == "setOnlineCheckEnabled" {
          let enabled = call.arguments as? Bool ?? false
          UserDefaults.standard.set(enabled, forKey: "onlineCheckEnabled")
          result(nil)
        } else if call.method == "getFreeOnlineChecksUsed" {
          let currentMonth = Self.currentYearMonth()
          let storedMonth = UserDefaults.standard.string(forKey: "freeOnlineChecksMonth")
          if storedMonth != currentMonth {
            UserDefaults.standard.set(currentMonth, forKey: "freeOnlineChecksMonth")
            UserDefaults.standard.set(0, forKey: "freeOnlineChecksUsed")
            result(0)
          } else {
            result(UserDefaults.standard.integer(forKey: "freeOnlineChecksUsed"))
          }
        } else if call.method == "setFreeOnlineChecksUsed" {
          let count = call.arguments as? Int ?? 0
          UserDefaults.standard.set(Self.currentYearMonth(), forKey: "freeOnlineChecksMonth")
          UserDefaults.standard.set(count, forKey: "freeOnlineChecksUsed")
          result(nil)
        } else if call.method == "getScanLogs" {
          result(UserDefaults.standard.string(forKey: "scanLogs"))
        } else if call.method == "saveScanLogs" {
          let payload = call.arguments as? String ?? "[]"
          UserDefaults.standard.set(payload, forKey: "scanLogs")
          result(nil)
        } else if call.method == "getDeviceId" {
          if let existing = UserDefaults.standard.string(forKey: "familyDeviceId"), !existing.isEmpty {
            result(existing)
          } else {
            let created = UUID().uuidString.lowercased()
            UserDefaults.standard.set(created, forKey: "familyDeviceId")
            result(created)
          }
        } else if call.method == "getFamilyState" {
          result(UserDefaults.standard.string(forKey: "familyState"))
        } else if call.method == "saveFamilyState" {
          if let payload = call.arguments as? String, !payload.isEmpty {
            UserDefaults.standard.set(payload, forKey: "familyState")
          } else {
            UserDefaults.standard.removeObject(forKey: "familyState")
          }
          result(nil)
        } else if call.method == "getTrustedDomains" {
          result(UserDefaults.standard.string(forKey: "trustedDomains"))
        } else if call.method == "saveTrustedDomains" {
          let payload = call.arguments as? String ?? "[]"
          UserDefaults.standard.set(payload, forKey: "trustedDomains")
          result(nil)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
      self.shareChannel = channel

      let qr = FlutterMethodChannel(name: "linksniff/qr", binaryMessenger: messenger)
      qr.setMethodCallHandler { [weak self] call, result in
        guard let self = self else {
          result(nil)
          return
        }
        if call.method == "scanQr" {
          self.presentQrScanner(result: result)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
      self.qrChannel = qr

      let tips = FlutterMethodChannel(name: "linksniff/tips", binaryMessenger: messenger)
      tips.setMethodCallHandler { [weak self] call, result in
        guard let self = self else {
          result(nil)
          return
        }
        if call.method == "loadProducts" {
          self.loadTipProducts(result: result)
        } else if call.method == "purchaseTip",
                  let args = call.arguments as? [String: Any],
                  let productId = args["productId"] as? String {
          self.purchaseTip(productId: productId, result: result)
        } else if call.method == "loadProProducts" {
          self.loadProProducts(result: result)
        } else if call.method == "purchasePro",
                  let args = call.arguments as? [String: Any],
                  let productId = args["productId"] as? String {
          self.purchasePro(productId: productId, result: result)
        } else if call.method == "restorePurchases" {
          self.restorePurchases(result: result)
        } else if call.method == "getProStatus" {
          self.getProStatus(result: result)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
      self.tipsChannel = tips
      self.listenForTipTransactions()
    }
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    let scheme = url.scheme?.lowercased() ?? ""
    if scheme.hasPrefix("sharemedia-") || scheme == "linksniff" {
      handleIncomingShareURL(url)
      return true
    }
    return super.application(app, open: url, options: options)
  }

  func handleIncomingShareURL(_ url: URL) {
    guard let extracted = extractSharedUrl(from: url) ?? consumeShortcutUrl() ?? consumeSharedDefaults(),
          !extracted.isEmpty else {
      return
    }
    _ = consumeShortcutUrl()
    _ = consumeSharedDefaults()
    enqueueIncomingUrl(extracted)
  }

  func enqueueIncomingUrl(_ extracted: String) {
    let trimmed = extracted.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    pendingSharedUrl = trimmed

    DispatchQueue.main.async { [weak self] in
      guard let self = self, let channel = self.shareChannel else { return }
      channel.invokeMethod("onSharedUrl", arguments: trimmed)
      self.pendingSharedUrl = nil
    }
  }

  func enqueueQuickAction(_ actionType: String) {
    let trimmed = actionType.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    pendingQuickAction = trimmed

    DispatchQueue.main.async { [weak self] in
      guard let self = self, let channel = self.shareChannel else { return }
      channel.invokeMethod("onQuickAction", arguments: trimmed)
      self.pendingQuickAction = nil
    }
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler([.banner, .sound])
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    if let url = response.notification.request.content.userInfo["url"] as? String,
       !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      enqueueIncomingUrl(url)
    }
    completionHandler()
  }

  private func listenForTipTransactions() {
    guard #available(iOS 15.0, *) else { return }
    Task.detached { [weak self] in
      for await result in Transaction.updates {
        if case .verified(let transaction) = result {
          await transaction.finish()
          await self?.refreshAndNotifyProStatus()
        }
      }
    }
  }

  private func cachedProSnapshot() -> (isPro: Bool, planId: String?) {
    let isPro = UserDefaults.standard.bool(forKey: isProEntitledKey)
    let planId = UserDefaults.standard.string(forKey: proPlanIdKey)
    return (isPro, planId)
  }

  @available(iOS 15.0, *)
  private func refreshProEntitlements() async -> (isPro: Bool, planId: String?) {
    var activePlanId: String?
    for await result in Transaction.currentEntitlements {
      guard case .verified(let transaction) = result else { continue }
      guard transaction.revocationDate == nil else { continue }
      if let expirationDate = transaction.expirationDate, expirationDate < Date() {
        continue
      }
      if transaction.productID == proFamilyProductId {
        activePlanId = proFamilyProductId
        break
      }
      if transaction.productID == proPersonalProductId {
        activePlanId = proPersonalProductId
      }
    }

    let isPro = activePlanId != nil
    UserDefaults.standard.set(isPro, forKey: isProEntitledKey)
    if let activePlanId = activePlanId {
      UserDefaults.standard.set(activePlanId, forKey: proPlanIdKey)
    } else {
      UserDefaults.standard.removeObject(forKey: proPlanIdKey)
    }
    return (isPro, activePlanId)
  }

  @available(iOS 15.0, *)
  private func refreshAndNotifyProStatus() async {
    let snapshot = await refreshProEntitlements()
    await MainActor.run { [weak self] in
      guard let channel = self?.tipsChannel else { return }
      var payload: [String: Any] = ["isPro": snapshot.isPro]
      if let planId = snapshot.planId {
        payload["planId"] = planId
      }
      channel.invokeMethod("onProStatusChanged", arguments: payload)
    }
  }

  private func getProStatus(result: @escaping FlutterResult) {
    guard #available(iOS 15.0, *) else {
      let cached = cachedProSnapshot()
      var payload: [String: Any] = ["isPro": cached.isPro]
      if let planId = cached.planId {
        payload["planId"] = planId
      }
      result(payload)
      return
    }
    Task {
      let snapshot = await refreshProEntitlements()
      DispatchQueue.main.async {
        var payload: [String: Any] = ["isPro": snapshot.isPro]
        if let planId = snapshot.planId {
          payload["planId"] = planId
        }
        result(payload)
      }
    }
  }

  private func loadProProducts(result: @escaping FlutterResult) {
    guard #available(iOS 15.0, *) else {
      result([])
      return
    }
    Task {
      do {
        let products = try await Product.products(for: proProductIds)
        let payload: [[String: String]] = products.map { product in
          let planType = product.id == self.proFamilyProductId ? "family" : "personal"
          return [
            "id": product.id,
            "displayName": product.displayName,
            "displayPrice": product.displayPrice,
            "type": planType,
          ]
        }
        DispatchQueue.main.async {
          result(payload)
        }
      } catch {
        DispatchQueue.main.async {
          result([])
        }
      }
    }
  }

  private func purchasePro(productId: String, result: @escaping FlutterResult) {
    guard proProductIds.contains(productId) else {
      result("not_found")
      return
    }
    guard #available(iOS 15.0, *) else {
      result("unsupported")
      return
    }
    Task {
      do {
        let products = try await Product.products(for: [productId])
        guard let product = products.first else {
          DispatchQueue.main.async { result("not_found") }
          return
        }
        let purchaseResult = try await product.purchase()
        switch purchaseResult {
        case .success(let verification):
          if case .verified(let transaction) = verification {
            await transaction.finish()
            _ = await self.refreshProEntitlements()
            DispatchQueue.main.async { result("purchased") }
          } else {
            DispatchQueue.main.async { result("unverified") }
          }
        case .userCancelled:
          DispatchQueue.main.async { result("cancelled") }
        case .pending:
          DispatchQueue.main.async { result("pending") }
        @unknown default:
          DispatchQueue.main.async { result("failed") }
        }
      } catch {
        DispatchQueue.main.async { result("failed") }
      }
    }
  }

  private func restorePurchases(result: @escaping FlutterResult) {
    guard #available(iOS 15.0, *) else {
      result(["status": "unsupported", "isPro": false])
      return
    }
    Task {
      do {
        try await AppStore.sync()
        let snapshot = await self.refreshProEntitlements()
        DispatchQueue.main.async {
          var payload: [String: Any] = [
            "status": snapshot.isPro ? "restored" : "none",
            "isPro": snapshot.isPro,
          ]
          if let planId = snapshot.planId {
            payload["planId"] = planId
          }
          result(payload)
        }
      } catch {
        DispatchQueue.main.async {
          let cached = self.cachedProSnapshot()
          var payload: [String: Any] = [
            "status": "failed",
            "isPro": cached.isPro,
          ]
          if let planId = cached.planId {
            payload["planId"] = planId
          }
          result(payload)
        }
      }
    }
  }

  private func loadTipProducts(result: @escaping FlutterResult) {
    guard #available(iOS 15.0, *) else {
      result([])
      return
    }
    Task {
      do {
        let products = try await Product.products(for: tipProductIds)
          .sorted { $0.price < $1.price }
        let payload: [[String: String]] = products.map { product in
          [
            "id": product.id,
            "displayName": product.displayName,
            "displayPrice": product.displayPrice,
          ]
        }
        DispatchQueue.main.async {
          result(payload)
        }
      } catch {
        DispatchQueue.main.async {
          result([])
        }
      }
    }
  }

  private func purchaseTip(productId: String, result: @escaping FlutterResult) {
    guard #available(iOS 15.0, *) else {
      result("unsupported")
      return
    }
    Task {
      do {
        let products = try await Product.products(for: [productId])
        guard let product = products.first else {
          DispatchQueue.main.async { result("not_found") }
          return
        }
        let purchaseResult = try await product.purchase()
        switch purchaseResult {
        case .success(let verification):
          if case .verified(let transaction) = verification {
            await transaction.finish()
            DispatchQueue.main.async { result("purchased") }
          } else {
            DispatchQueue.main.async { result("unverified") }
          }
        case .userCancelled:
          DispatchQueue.main.async { result("cancelled") }
        case .pending:
          DispatchQueue.main.async { result("pending") }
        @unknown default:
          DispatchQueue.main.async { result("failed") }
        }
      } catch {
        DispatchQueue.main.async { result("failed") }
      }
    }
  }

  private func presentQrScanner(result: @escaping FlutterResult) {
    guard AVCaptureDevice.default(for: .video) != nil else {
      result(FlutterError(code: "no_camera", message: "Camera is not available on this device.", details: nil))
      return
    }

    switch AVCaptureDevice.authorizationStatus(for: .video) {
    case .authorized:
      openScannerViewController(result: result)
    case .notDetermined:
      AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
        DispatchQueue.main.async {
          if granted {
            self?.openScannerViewController(result: result)
          } else {
            result(FlutterError(code: "camera_denied", message: "Camera permission was denied. Enable it in Settings > LinkSniff.", details: nil))
          }
        }
      }
    case .denied, .restricted:
      result(FlutterError(code: "camera_denied", message: "Camera permission is denied. Enable it in Settings > LinkSniff.", details: nil))
    @unknown default:
      result(FlutterError(code: "camera_unavailable", message: "Camera is unavailable.", details: nil))
    }
  }

  private func openScannerViewController(result: @escaping FlutterResult) {
    DispatchQueue.main.async {
      guard let rootVc = self.topMostViewController() else {
        result(FlutterError(code: "no_presenter", message: "Unable to open camera screen.", details: nil))
        return
      }
      let scanner = QrScannerViewController { scanned in
        result(scanned)
      }
      scanner.modalPresentationStyle = .fullScreen
      rootVc.present(scanner, animated: true)
    }
  }

  private func presentShareSheet(
    customText: String? = nil,
    customUrl: String? = nil,
    result: @escaping FlutterResult
  ) {
    DispatchQueue.main.async {
      guard let rootVc = self.topMostViewController() else {
        result(FlutterError(code: "no_presenter", message: "Unable to open share sheet.", details: nil))
        return
      }
      let shareText = (customText?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
        ? customText!
        : "Sniff out phishy links before you tap — keep yourself and your friends safe with LinkSniff!"
      var items: [Any] = [shareText]
      if customText == nil {
        let fallbackUrl = (customUrl?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
          ? customUrl!.trimmingCharacters(in: .whitespacesAndNewlines)
          : "https://linksniff.app"
        if let url = URL(string: fallbackUrl) {
          items.append(url)
        }
      } else if let customUrl = customUrl, let url = URL(string: customUrl) {
        items.append(url)
      }
      let activityVc = UIActivityViewController(activityItems: items, applicationActivities: nil)
      if let popover = activityVc.popoverPresentationController {
        popover.sourceView = rootVc.view
        popover.sourceRect = CGRect(x: rootVc.view.bounds.midX, y: 80, width: 1, height: 1)
      }
      rootVc.present(activityVc, animated: true)
      result(nil)
    }
  }

  private func presentShareSheetGuide(
    urlString: String?,
    result: @escaping FlutterResult
  ) {
    DispatchQueue.main.async {
      guard let rootVc = self.topMostViewController() else {
        result(FlutterError(code: "no_presenter", message: "Unable to open share sheet.", details: nil))
        return
      }
      let target = (urlString?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
        ? urlString!.trimmingCharacters(in: .whitespacesAndNewlines)
        : "https://example.com"
      let sampleUrl = URL(string: target) ?? URL(string: "https://example.com")!
      let activityVc = UIActivityViewController(activityItems: [sampleUrl], applicationActivities: nil)
      var didReply = false
      activityVc.completionWithItemsHandler = { _, completed, _, _ in
        guard !didReply else { return }
        didReply = true
        DispatchQueue.main.async {
          result(completed)
        }
      }
      if let popover = activityVc.popoverPresentationController {
        popover.sourceView = rootVc.view
        popover.sourceRect = CGRect(x: rootVc.view.bounds.midX, y: rootVc.view.bounds.midY, width: 1, height: 1)
      }
      rootVc.present(activityVc, animated: true)
    }
  }

  private func topMostViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
    let keyWindow = scenes
      .flatMap { $0.windows }
      .first { $0.isKeyWindow } ?? scenes.first?.windows.first
    var current = keyWindow?.rootViewController
    while let presented = current?.presentedViewController {
      current = presented
    }
    return current
  }

  private func extractSharedUrl(from url: URL) -> String? {
    if url.scheme?.lowercased() == "linksniff" {
      if let components = URLComponents(url: url, resolvingAgainstBaseURL: false), let param = components.queryItems?.first(where: { $0.name == "url" })?.value {
        let trimmed = param.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
      }
      return nil
    }
    let abs = url.absoluteString
    guard let range = abs.range(of: "dataUrl=") else { return nil }
    let encoded = String(abs[range.upperBound...])
    return encoded.removingPercentEncoding?.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private func consumeShortcutUrl() -> String? {
    guard let defaults = UserDefaults(suiteName: appGroupId),
          let value = defaults.string(forKey: LinkSniffSharedBridge.shortcutUrlKey) else {
      return nil
    }
    defaults.removeObject(forKey: LinkSniffSharedBridge.shortcutUrlKey)
    defaults.synchronize()
    let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? nil : trimmed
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

final class QrScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
  private let onResult: (String?) -> Void
  private var captureSession: AVCaptureSession?
  private var previewLayer: AVCaptureVideoPreviewLayer?
  private var didFinish = false

  init(onResult: @escaping (String?) -> Void) {
    self.onResult = onResult
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .black
    setupCamera()
    setupOverlay()
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    previewLayer?.frame = view.bounds
  }

  private func setupCamera() {
    let session = AVCaptureSession()
    guard let device = AVCaptureDevice.default(for: .video),
          let input = try? AVCaptureDeviceInput(device: device),
          session.canAddInput(input) else {
      finish(with: nil)
      return
    }
    session.addInput(input)

    let output = AVCaptureMetadataOutput()
    guard session.canAddOutput(output) else {
      finish(with: nil)
      return
    }
    session.addOutput(output)
    output.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
    output.metadataObjectTypes = [.qr]

    let preview = AVCaptureVideoPreviewLayer(session: session)
    preview.videoGravity = .resizeAspectFill
    preview.frame = view.bounds
    view.layer.addSublayer(preview)

    self.captureSession = session
    self.previewLayer = preview

    DispatchQueue.global(qos: .userInitiated).async {
      session.startRunning()
    }
  }

  private func setupOverlay() {
    let frameView = UIView()
    frameView.translatesAutoresizingMaskIntoConstraints = false
    frameView.layer.borderColor = UIColor.white.cgColor
    frameView.layer.borderWidth = 3
    frameView.layer.cornerRadius = 24
    frameView.backgroundColor = .clear
    view.addSubview(frameView)

    let hintLabel = UILabel()
    hintLabel.translatesAutoresizingMaskIntoConstraints = false
    hintLabel.text = "Point camera at a QR code"
    hintLabel.textColor = .white
    hintLabel.font = .systemFont(ofSize: 18, weight: .semibold)
    hintLabel.textAlignment = .center
    hintLabel.backgroundColor = UIColor.black.withAlphaComponent(0.55)
    hintLabel.layer.cornerRadius = 14
    hintLabel.clipsToBounds = true
    view.addSubview(hintLabel)

    let closeButton = UIButton(type: .system)
    closeButton.translatesAutoresizingMaskIntoConstraints = false
    closeButton.setTitle("Cancel", for: .normal)
    closeButton.setTitleColor(.white, for: .normal)
    closeButton.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
    closeButton.backgroundColor = UIColor.black.withAlphaComponent(0.55)
    closeButton.layer.cornerRadius = 20
    closeButton.contentEdgeInsets = UIEdgeInsets(top: 10, left: 18, bottom: 10, right: 18)
    closeButton.addTarget(self, action: #selector(didTapCancel), for: .touchUpInside)
    view.addSubview(closeButton)

    NSLayoutConstraint.activate([
      frameView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      frameView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
      frameView.widthAnchor.constraint(equalToConstant: 250),
      frameView.heightAnchor.constraint(equalToConstant: 250),

      hintLabel.bottomAnchor.constraint(equalTo: frameView.topAnchor, constant: -24),
      hintLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      hintLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 250),
      hintLabel.heightAnchor.constraint(equalToConstant: 40),

      closeButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 14),
      closeButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -18),
    ])
  }

  @objc private func didTapCancel() {
    finish(with: nil)
  }

  func metadataOutput(
    _ output: AVCaptureMetadataOutput,
    didOutput metadataObjects: [AVMetadataObject],
    from connection: AVCaptureConnection
  ) {
    guard !didFinish,
          let readable = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
          let value = readable.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines),
          !value.isEmpty else {
      return
    }
    finish(with: value)
  }

  private func finish(with value: String?) {
    guard !didFinish else { return }
    didFinish = true
    captureSession?.stopRunning()
    dismiss(animated: true) { [onResult] in
      onResult(value)
    }
  }
}
