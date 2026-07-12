# Just Push-Ups

> The leanest push-up counter — no accounts, no tracking, only push-ups.

[![Platform: iOS 17+](https://img.shields.io/badge/Platform-iOS-lightgrey)](https://www.apple.com/ios/)
![Latest Tag](https://img.shields.io/github/v/tag/pschulzk/justpushups?color=brightgreen&label=latest%20tag&sort=semver)
![Last Commit](https://img.shields.io/github/last-commit/pschulzk/justpushups)

**Just Push-Ups** is a minimalist push-up tracker designed for everyone who values privacy and simplicity. No accounts, no tracking — only push-ups.

---

## ⚡️ Features

- **Simple & Fast:** No login required. Open the app and start moving.
- **Apple Health Integration:** Seamlessly share your workout data with the Apple Health app.
- **Privacy-First:** No account, no analytics, no tracking.

## 🔒 Privacy Policy

_Last updated: January 2026_

Just Push-Ups is committed to protecting your privacy. This policy explains how we handle your data.

### 1. Data Collection & Storage

Just Push-Ups does not collect, store, or transmit any personal data to external servers. All workout history is stored locally on your device.

### 2. Apple Health (HealthKit) Integration

Our app offers optional integration with Apple Health.

- **Write-Only Access:** Just Push-Ups only requests permission to **write** (save) workout data (Push-ups) to Apple Health.
- **No Reading:** We do not request permission to read any of your existing health data from Apple Health.
- **Usage:** This data is used solely to keep your personal fitness records centralized in the Apple Health ecosystem.
- **No Third-Parties:** We **do not** share, sell, or disclose your health data to any third-party advertising or marketing services.

### 3. Data Deletion

Since all data is stored on your device or in your personal iCloud/HealthKit, you can delete your data at any time by deleting the app.

- Local Data: All workout history stored within Just Push-Ups is permanently deleted when you uninstall the app from your device.
- HealthKit Data: Workouts synced to Apple Health remain in your Health app. You can manage or delete these records at any time directly within the Apple Health app (Browse > Activity > Workouts > Show All Data).
- Account Deletion: Since Just Push-Ups does not use accounts or cloud servers, there is no "account" to delete.

## 🆘 Support & Contact

Need help or want to suggest a feature?
Please [Open a GitHub Issue](https://github.com/pschulzk/justpushups/issues/new).

## ⚖️ Legal & Imprint

**Imprint (Impressum)**

Philip Gilbert Schulz-Klingauf – EPU\
Josefstädter Straße 16, 1080 Wien, Österreich

UID: ATU68101305\
E-Mail: philip.schulz-klingauf@solidgroup.agency\
Telefon: +43 680 3161458

Supervisory authority: Magistratisches Bezirksamt des VIII. Bezirkes\
Chamber membership: WKO

Supervisory authority (media): Kommunikationsbehörde Austria – KommAustria,\
Mariahilfer Straße 77–79, 1060 Wien, Österreich

- **EULA:** Just Push-Ups app distributed via Apple App Store is governed by the [Apple Standard EULA](https://www.apple.com/legal/internet-services/itunes/dev/stdeula/).

---

## 🛠 Development

Built with **Flutter**.
Apple Device and Signing required to run the iOS app.

### Setup locally:

```bash
git clone https://github.com/pschulzk/justpushups.git
cd justpushups
flutter pub get
cd ios && pod install
flutter run
```

### Known warnings

**iOS builds print a Swift Package Manager warning.** The `health` plugin ships
no SPM package, so Flutter falls back to CocoaPods and warns that this will
become a hard error in a future release. This is upstream in
[carp-dk/carp-health-flutter](https://github.com/carp-dk/carp-health-flutter) and
cannot be fixed here — it clears when the plugin adds SPM support. `pod install`
remains required for iOS.
