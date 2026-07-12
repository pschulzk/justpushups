#!/bin/sh

# Fail immediately if any command fails
set -e

# 1. Move to the project root (where pubspec.yaml is)
cd "$CI_PRIMARY_REPOSITORY_PATH"

# 2. Install Flutter
# Pinned to an exact tag, not the moving "stable" branch: an unpinned clone
# means an SDK release can break the build with no local warning.
FLUTTER_VERSION="3.44.5"
git clone https://github.com/flutter/flutter.git --depth 1 -b "$FLUTTER_VERSION" $HOME/flutter
export PATH="$PATH:$HOME/flutter/bin"

# 3. Prepare Flutter
flutter precache --ios
flutter pub get

# 3b. Stamp the build version.
# CFBundleShortVersionString / CFBundleVersion in Info.plist resolve from
# FLUTTER_BUILD_NAME / FLUTTER_BUILD_NUMBER in the (git-ignored) Generated.xcconfig.
# `flutter pub get` would leave the build number pinned to pubspec's "+1", so every
# Xcode Cloud build would upload as build 1 — App Store Connect rejects duplicate
# build numbers. Override it with Xcode Cloud's unique, monotonically increasing
# CI_BUILD_NUMBER so each build is always valid and selectable for review.
# The marketing version (build name) is left to come from pubspec (1.0.0).
flutter build ios --config-only --no-codesign --build-number="${CI_BUILD_NUMBER:-1}"

# 4. Install CocoaPods and Pods
brew install cocoapods
cd ios && pod install

exit 0
