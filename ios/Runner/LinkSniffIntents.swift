import AppIntents
import Foundation
import UIKit
import UserNotifications

@available(iOS 16.0, *)
struct CheckLinkIntent: AppIntent {
  static var title: LocalizedStringResource = "Check Link with LinkSniff"
  static var description = IntentDescription(
    "Inspects a URL (or your clipboard) for phishing signs and returns a quick verdict without leaving your current app."
  )
  static var openAppWhenRun: Bool = false

  @Parameter(
    title: "Link",
    description: "The URL to inspect. Leave blank to check the link on your clipboard."
  )
  var url: String?

  @MainActor
  func perform() async throws -> some IntentResult & ProvidesDialog {
    let rawInput = (url?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
      ? url!.trimmingCharacters(in: .whitespacesAndNewlines)
      : (UIPasteboard.general.string ?? UIPasteboard.general.url?.absoluteString ?? "")
          .trimmingCharacters(in: .whitespacesAndNewlines)

    guard let extracted = LinkSniffQuickInspector.extractFirstUrl(from: rawInput) else {
      return .result(
        dialog: IntentDialog(
          "No web link found. Copy a link first or pass a URL to Check Link with LinkSniff."
        )
      )
    }

    let report = LinkSniffQuickInspector.inspect(extracted)
    return .result(dialog: IntentDialog(stringLiteral: report.summary))
  }
}

@available(iOS 16.0, *)
struct OpenLinkInLinkSniffIntent: AppIntent {
  static var title: LocalizedStringResource = "Deep Scan in LinkSniff"
  static var description = IntentDescription(
    "Opens LinkSniff with a URL (or your clipboard) for a full local and online safety scan."
  )
  static var openAppWhenRun: Bool = true

  @Parameter(
    title: "Link",
    description: "The URL to inspect. Leave blank to use the link on your clipboard."
  )
  var url: String?

  @MainActor
  func perform() async throws -> some IntentResult {
    let rawInput = (url?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
      ? url!.trimmingCharacters(in: .whitespacesAndNewlines)
      : (UIPasteboard.general.string ?? UIPasteboard.general.url?.absoluteString ?? "")
          .trimmingCharacters(in: .whitespacesAndNewlines)

    let target = LinkSniffQuickInspector.extractFirstUrl(from: rawInput) ?? rawInput
    if !target.isEmpty {
      LinkSniffSharedBridge.enqueueShortcutUrl(target)
    }
    return .result()
  }
}

@available(iOS 16.0, *)
struct NotifyLinkCheckIntent: AppIntent {
  static var title: LocalizedStringResource = "Check Link & Notify"
  static var description = IntentDescription(
    "Inspects a URL (or your clipboard) for phishing signs and posts a notification banner with the verdict. Great for Messages automations."
  )
  static var openAppWhenRun: Bool = false

  @Parameter(
    title: "Link",
    description: "The URL to inspect. Leave blank to check the link on your clipboard."
  )
  var url: String?

  @MainActor
  func perform() async throws -> some IntentResult & ProvidesDialog {
    let rawInput = (url?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
      ? url!.trimmingCharacters(in: .whitespacesAndNewlines)
      : (UIPasteboard.general.string ?? UIPasteboard.general.url?.absoluteString ?? "")
          .trimmingCharacters(in: .whitespacesAndNewlines)

    guard let extracted = LinkSniffQuickInspector.extractFirstUrl(from: rawInput) else {
      return .result(
        dialog: IntentDialog(
          "No web link found. Copy a link first or pass a URL to Check Link & Notify."
        )
      )
    }

    let report = LinkSniffQuickInspector.inspect(extracted)
    let title = switch report.risk {
    case "High Risk": "Sniffy caught a risky link"
    case "Caution": "Sniffy says: Use caution"
    default: "No red flags spotted"
    }

    let center = UNUserNotificationCenter.current()
    let settings = await center.notificationSettings()
    var canPost = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
    if settings.authorizationStatus == .notDetermined {
      canPost = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    if canPost {
      let content = UNMutableNotificationContent()
      content.title = title
      content.body = report.summary
      content.sound = .default
      content.userInfo = ["url": extracted]

      let request = UNNotificationRequest(
        identifier: "linksniff-check-\(UUID().uuidString)",
        content: content,
        trigger: nil
      )
      try? await center.add(request)
    }

    return .result(dialog: IntentDialog(stringLiteral: report.summary))
  }
}

@available(iOS 16.0, *)
struct LinkSniffShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: CheckLinkIntent(),
      phrases: [
        "Check this link with \(.applicationName)",
        "Sniff link with \(.applicationName)",
        "Is this link safe with \(.applicationName)",
      ],
      shortTitle: "Check Link",
      systemImageName: "shield.lefthalf.filled"
    )
    AppShortcut(
      intent: OpenLinkInLinkSniffIntent(),
      phrases: [
        "Open link in \(.applicationName)",
        "Deep scan link in \(.applicationName)",
      ],
      shortTitle: "Deep Scan Link",
      systemImageName: "magnifyingglass.circle"
    )
    AppShortcut(
      intent: NotifyLinkCheckIntent(),
      phrases: [
        "Check and notify link with \(.applicationName)",
        "Send link alert with \(.applicationName)",
      ],
      shortTitle: "Check & Notify",
      systemImageName: "bell.badge.shield.half.filled"
    )
  }
}

enum LinkSniffSharedBridge {
  static let appGroupId = "group.app.linksniff.linksniff"
  static let shortcutUrlKey = "PendingShortcutUrl"

  static func enqueueShortcutUrl(_ url: String) {
    let trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }

    if let defaults = UserDefaults(suiteName: appGroupId) {
      defaults.set(trimmed, forKey: shortcutUrlKey)
      defaults.synchronize()
    }

    DispatchQueue.main.async {
      if let appDelegate = UIApplication.shared.delegate as? AppDelegate {
        appDelegate.enqueueIncomingUrl(trimmed)
      }
    }
  }
}

private enum LinkSniffQuickInspector {
  private static let riskyTlds: Set<String> = [
    "zip", "mov", "top", "xyz", "click", "link", "gq", "tk", "ml", "cf", "ga", "work", "support",
  ]

  static func extractFirstUrl(from text: String) -> String? {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }

    if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) {
      let range = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
      if let match = detector.firstMatch(in: trimmed, options: [], range: range),
         let url = match.url,
         let scheme = url.scheme?.lowercased(),
         scheme == "http" || scheme == "https" {
        return url.absoluteString
      }
    }

    if !trimmed.contains(" "), !trimmed.contains("://"), trimmed.contains(".") {
      let candidate = "https://\(trimmed)"
      if let parsed = URL(string: candidate), parsed.host?.isEmpty == false {
        return candidate
      }
    }
    return nil
  }

  static func inspect(_ rawUrl: String) -> (risk: String, summary: String) {
    guard let components = URLComponents(string: rawUrl),
          let host = components.host?.lowercased(),
          !host.isEmpty else {
      return ("Caution", "Could not parse a valid web domain from that link.")
    }

    var highSignals: [String] = []
    var cautionSignals: [String] = []

    if components.scheme?.lowercased() != "https" {
      cautionSignals.append("not encrypted (HTTP)")
    }
    if components.user != nil || components.password != nil {
      highSignals.append("contains hidden @ login credentials")
    }
    if host.contains("xn--") {
      highSignals.append("uses Punycode characters (possible look-alike)")
    }
    if isRawIp(host) {
      highSignals.append("points directly to an IP address")
    }

    let labels = host.split(separator: ".").map(String.init)
    if let tld = labels.last, riskyTlds.contains(tld) {
      cautionSignals.append("uses high-risk .\(tld) domain")
    }
    if labels.count >= 4 {
      cautionSignals.append("has deep subdomains (\(labels.count) levels)")
    }

    if !highSignals.isEmpty {
      let reasons = (highSignals + cautionSignals).joined(separator: "; ")
      return ("High Risk", "High Risk (\(host)): \(reasons). Open LinkSniff for a deep scan.")
    }
    if !cautionSignals.isEmpty {
      let reasons = cautionSignals.joined(separator: "; ")
      return ("Caution", "Use Caution (\(host)): \(reasons).")
    }
    return ("Safe", "No red flags spotted on device: \(host) (HTTPS, no structural red flags).")
  }

  private static func isRawIp(_ host: String) -> Bool {
    let parts = host.split(separator: ".")
    if parts.count == 4, parts.allSatisfy({ Int($0) != nil }) {
      return true
    }
    return host.contains(":")
  }
}
