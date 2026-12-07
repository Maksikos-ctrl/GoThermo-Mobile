#!/usr/bin/env bash
# Builds the release APK and publishes it as a GitHub release, in one go.
#
#   bash tool/publish_release.sh "Notes for this version"
#
# The tag comes from pubspec.yaml (version: 0.10.1+15 -> v0.10.1). The APK is attached as
# GoThermo-android.apk, which is the name the website looks for. If the release exists
# already, the file is replaced. Needs the GitHub CLI: brew install gh && gh auth login
set -euo pipefail
cd "$(dirname "$0")/.."

command -v gh >/dev/null || { echo "Install the GitHub CLI first: brew install gh && gh auth login" >&2; exit 1; }

VER=$(grep '^version:' pubspec.yaml | sed -E 's/version:[[:space:]]*([0-9.]+).*/\1/')
TAG="v$VER"
NOTES="${1:-GoThermo for Android $TAG}"

bash tool/release_android.sh

APK=/tmp/GoThermo-android.apk
cp build/app/outputs/flutter-apk/app-release.apk "$APK"

if gh release view "$TAG" >/dev/null 2>&1; then
  gh release upload "$TAG" "$APK" --clobber
  echo "Updated the APK of $TAG"
else
  gh release create "$TAG" "$APK" --title "$TAG" --notes "$NOTES"
fi
echo
echo "Done. Download link: https://github.com/Maksikos-ctrl/GoThermo-Mobile/releases/latest/download/GoThermo-android.apk"
