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
            finishExtension()
            return
        }

        for provider in attachments {
            if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.url.identifier, options: nil) { [weak self] data, _ in
                    guard let self = self else { return }
                    if let url = data as? URL {
                        self.sendToHost(url.absoluteString)
                        return
                    }
                    if let nsUrl = data as? NSURL, let str = nsUrl.absoluteString {
                        self.sendToHost(str)
                        return
                    }
                    if let dataBlob = data as? Data,
                       let str = String(data: dataBlob, encoding: .utf8),
                       !str.isEmpty {
                        self.sendToHost(str)
                        return
                    }
                    self.finishExtension()
                }
                return
            }
        }

        for provider in attachments {
            if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { [weak self] data, _ in
                    guard let self = self else { return }
                    if let text = data as? String {
                        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty {
                            self.sendToHost(trimmed)
                            return
                        }
                    }
                    self.finishExtension()
                }
                return
            }
        }

        finishExtension()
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

            var allowed = CharacterSet.urlQueryAllowed
            allowed.remove(charactersIn: "+&=")
            let encoded = value.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""

            guard let url = URL(string: "ShareMedia-\(hostBundleId)://dataUrl=\(encoded)") else {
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
                application.open(url, options: [:]) { [weak self] _ in
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        self?.finishExtension()
                    }
                }
                return
            }
            responder = current.next
        }
        finishExtension()
    }

    private func finishExtension() {
        DispatchQueue.main.async {
            self.extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
        }
    }
}
