---
trigger: glob
globs:
  - "android/**"
description: Android manifest, Gradle, Kotlin bridge, and shortcut rules for LinkSniff
---

# Android Native Rules

- **Package & ID:** `namespace` and `applicationId` in `android/app/build.gradle.kts` are `com.app.linksniff`. Kotlin entry point is `android/app/src/main/kotlin/com/app/linksniff/MainActivity.kt`.
- **Share Sheet label:** Keep `android:label="Sniff"` on the `android.intent.action.SEND` intent filter in `AndroidManifest.xml`.
- **Quick actions:** Only expose `paste_and_sniff` (`com.app.linksniff.ACTION_PASTE_AND_SNIFF`) in `res/xml/shortcuts.xml` until an Android QR scanner (`linksniff/qr`) is implemented.
- **Dependency pinning:** Keep `receive_sharing_intent: ^1.8.1` in `pubspec.yaml` for Gradle 8.14 / AGP 8.11.1 compatibility.
- **Note:** Monthly free online check reset and Play Billing are not yet wired on Android (iOS only).
