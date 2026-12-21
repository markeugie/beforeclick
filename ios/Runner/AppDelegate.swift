import AVFoundation
import Flutter
import StoreKit
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let appGroupId = "group.app.beforeclick.beforeclick"
  private let sharedKey = "SharedKey"
  private let tipProductIds = ["beforeclick_tip_coffee", "beforeclick_tip_lunch"]
  private var shareChannel: FlutterMethodChannel?
  private var qrChannel: FlutterMethodChannel?
  private var tipsChannel: FlutterMethodChannel?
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
          let url = self.pendingSharedUrl ?? self.consumeShortcutUrl() ?? self.consumeSharedDefaults()
          self.pendingSharedUrl = nil
          result(url)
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
          let text = UIPasteboard.general.string ?? UIPasteboard.general.url?.absoluteString
          result(text?.trimmingCharacters(in: .whitespacesAndNewlines))
        } else if call.method == "getShareSheetPinned" {
          result(UserDefaults.standard.bool(forKey: "shareSheetPinned"))
        } else if call.method == "setShareSheetPinned" {
          let pinned = call.arguments as? Bool ?? false
          UserDefaults.standard.set(pinned, forKey: "shareSheetPinned")
          result(nil)
        } else if call.method == "getHasSeenOnboarding" {
          result(UserDefaults.standard.bool(forKey: "hasSeenOnboarding"))
        } else if call.method == "setHasSeenOnboarding" {
          let seen = call.arguments as? Bool ?? false
          UserDefaults.standard.set(seen, forKey: "hasSeenOnboarding")
          result(nil)
        } else if call.method == "getOnlineCheckEnabled" {
          result(UserDefaults.standard.bool(forKey: "onlineCheckEnabled"))
        } else if call.method == "setOnlineCheckEnabled" {
          let enabled = call.arguments as? Bool ?? false
          UserDefaults.standard.set(enabled, forKey: "onlineCheckEnabled")
          result(nil)
        } else if call.method == "getFreeOnlineChecksUsed" {
          result(UserDefaults.standard.integer(forKey: "freeOnlineChecksUsed"))
        } else if call.method == "setFreeOnlineChecksUsed" {
          let count = call.arguments as? Int ?? 0
          UserDefaults.standard.set(count, forKey: "freeOnlineChecksUsed")
          result(nil)
        } else if call.method == "getScanLogs" {
          result(UserDefaults.standard.string(forKey: "scanLogs"))
        } else if call.method == "saveScanLogs" {
          let payload = call.arguments as? String ?? "[]"
          UserDefaults.standard.set(payload, forKey: "scanLogs")
          result(nil)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
      self.shareChannel = channel

      let qr = FlutterMethodChannel(name: "beforeclick/qr", binaryMessenger: messenger)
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

      let tips = FlutterMethodChannel(name: "beforeclick/tips", binaryMessenger: messenger)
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

  private func listenForTipTransactions() {
    guard #available(iOS 15.0, *) else { return }
    Task.detached {
      for await result in Transaction.updates {
        if case .verified(let transaction) = result {
          await transaction.finish()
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
        items.append(URL(string: "https://github.com/markeugie/beforeclick")!)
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
