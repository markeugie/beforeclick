---
trigger: glob
globs:
  - "ios/**"
description: iOS native build, CocoaPods, Share Extension, and App Intents rules for LinkSniff
---

# iOS Native Rules

- **CocoaPods sync:** If Xcode fails with `The sandbox is not in sync with the Podfile.lock`, check `ios/Pods/Manifest.lock` against `ios/Podfile.lock`. When adding/updating pods, run `LANG=en_US.UTF-8 pod install` inside `ios/` (avoids Ruby `UnicodeNormalize` encoding error).
- **Plist validation:** After editing `ios/Runner/Info.plist`, validate syntax with `plutil -lint ios/Runner/Info.plist`.
- **Share Extension:** Display name must stay `Sniff` (`INFOPLIST_KEY_CFBundleDisplayName = Sniff` in `project.pbxproj`). App Group is `group.app.linksniff.linksniff`.
- **Quick Actions & Notifications:** `SceneDelegate.swift` forwards `UIApplicationShortcutItem` to `AppDelegate.enqueueQuickAction(_:)`; `AppDelegate` handles `UNUserNotificationCenterDelegate` and forwards tapped notification URLs via `enqueueIncomingUrl(_:)`.
- **Monthly free check keys (`UserDefaults.standard`):** `freeOnlineChecksMonth` (`yyyy-MM`, Gregorian, `en_US_POSIX`) and `freeOnlineChecksUsed`.
- **Simulator cache:** Reinstall the app on Simulator/device after changing Share Extension name, quick actions, or App Intents so iOS refreshes cached metadata.
