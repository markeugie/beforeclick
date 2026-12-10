import UIKit
import UniformTypeIdentifiers

class ShareViewController: UIViewController {
    // Must match the App Group checked on both Runner and ShareExtension in Xcode
    private let appGroupId = "group.app.beforeclick.beforeclick"
    private let sharedKey = "SharedKey"
    private var didHandleShare = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !didHandleShare else { return }
        didHandleShare = true
        forwardSharedItem()
    }

    private func forwardSharedItem() {
        guard let item = extensionContext?.inputItems.first as? NSExtensionItem,
              let attachments = item.attachments,
              !attachments.isEmpty else {
            NSLog("[BeforeClickShare] No attachments in extensionContext")
            finishExtension()
            return
        }

        loadNextAttachment(from: attachments, index: 0)
    }

    private func loadNextAttachment(from attachments: [NSItemProvider], index: Int) {
        guard index < attachments.count else {
            NSLog("[BeforeClickShare] No usable URL or text found in attachments")
            finishExtension()
            return
        }

        let provider = attachments[index]

        if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
            provider.loadItem(forTypeIdentifier: UTType.url.identifier, options: nil) { [weak self] data, error in
                guard let self = self else { return }
                if let extracted = self.extractString(from: data) {
                    self.sendToHost(extracted)
                    return
                }
                if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                    self.loadPlainText(from: provider) { text in
                        if let text = text {
                            self.sendToHost(text)
                        } else {
                            self.loadNextAttachment(from: attachments, index: index + 1)
                        }
                    }
                    return
                }
                if let error = error {
                    NSLog("[BeforeClickShare] UTType.url loadItem error: %@", error.localizedDescription)
                }
                self.loadNextAttachment(from: attachments, index: index + 1)
            }
            return
        }

        if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
            loadPlainText(from: provider) { [weak self] text in
                guard let self = self else { return }
                if let text = text {
                    self.sendToHost(text)
                } else {
                    self.loadNextAttachment(from: attachments, index: index + 1)
                }
            }
            return
        }

        loadNextAttachment(from: attachments, index: index + 1)
    }

    private func loadPlainText(from provider: NSItemProvider, completion: @escaping (String?) -> Void) {
        provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { [weak self] data, error in
            if let error = error {
                NSLog("[BeforeClickShare] UTType.plainText loadItem error: %@", error.localizedDescription)
            }
            completion(self?.extractString(from: data))
        }
    }

    private func extractString(from data: NSSecureCoding?) -> String? {
        let raw: String?
        if let url = data as? URL {
            raw = url.absoluteString
        } else if let nsUrl = data as? NSURL {
            raw = nsUrl.absoluteString
        } else if let text = data as? String {
            raw = text
        } else if let dataBlob = data as? Data {
            raw = String(data: dataBlob, encoding: .utf8)
        } else {
            raw = nil
        }

        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return nil
        }

        if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) {
            let range = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
            if let match = detector.firstMatch(in: trimmed, options: [], range: range),
               let matchedUrl = match.url?.absoluteString {
                return matchedUrl
            }
        }

        return trimmed
    }

    private func sendToHost(_ value: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            let defaults = UserDefaults(suiteName: self.appGroupId)
            defaults?.set([["path": value, "type": "text"]], forKey: self.sharedKey)
            defaults?.synchronize()

            let bundleId = Bundle.main.bundleIdentifier ?? ""
            let hostBundleId = bundleId.hasSuffix(".ShareExtension")
                ? String(bundleId.dropLast(".ShareExtension".count))
                : "com.example.beforeclick"

            let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
            let encoded = value.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""

            guard let url = URL(string: "ShareMedia-\(hostBundleId)://dataUrl=\(encoded)") else {
                NSLog("[BeforeClickShare] Failed to build ShareMedia URL")
                self.finishExtension()
                return
            }

            self.openHostApp(url)
        }
    }

    private func openHostApp(_ url: URL) {
        var responder: UIResponder? = self
        while let current = responder {
            if let application = current as? UIApplication {
                application.open(url, options: [:]) { [weak self] success in
                    if !success {
                        NSLog("[BeforeClickShare] UIApplication.open returned false, trying openURL:")
                        _ = application.perform(NSSelectorFromString("openURL:"), with: url)
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        self?.finishExtension()
                    }
                }
                return
            }
            responder = current.next
        }
        NSLog("[BeforeClickShare] No UIApplication in responder chain")
        finishExtension()
    }

    private func finishExtension() {
        DispatchQueue.main.async {
            self.extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
        }
    }
}
