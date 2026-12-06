#!/usr/bin/env bash
# Builds a release APK you can install on any Android phone.
#
#   bash tool/release_android.sh
#
# The first run makes a signing key (android/upload-keystore.jks) and writes
# android/key.properties with its password. BACK BOTH FILES UP somewhere safe
# (not git): with a new key, phones that have the app installed must reinstall it.
# It also prints the key's SHA-1, which Google sign-in needs for release builds.
set -euo pipefail
cd "$(dirname "$0")/.."

python3 tool/patch_platforms.py >/dev/null

# macOS has a fake /usr/bin/keytool that fails without a JDK, so look for a real one
# (Android Studio ships its own Java).
find_keytool() {
  local c
  for c in \
    "${JAVA_HOME:-/nonexistent}/bin/keytool" \
    "/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool" \
    "/Applications/Android Studio Preview.app/Contents/jbr/Contents/Home/bin/keytool" \
    "$HOME/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool" \
    "/opt/homebrew/opt/openjdk/bin/keytool" \
    "/opt/homebrew/opt/openjdk@17/bin/keytool" \
    "/usr/local/opt/openjdk/bin/keytool" \
    "$(command -v keytool 2>/dev/null || true)"; do
    if [ -x "$c" ] && "$c" -help >/dev/null 2>&1; then
      echo "$c"
      return 0
    fi
  done
  return 1
}
KEYTOOL=$(find_keytool) || {
  echo "Could not find a working keytool. Install Android Studio or a JDK (brew install openjdk@17)," >&2
  echo "or set JAVA_HOME to a JDK and run this again." >&2
  exit 1
}

KEYSTORE=android/upload-keystore.jks
PROPS=android/key.properties

if [ ! -f "$PROPS" ]; then
  if [ -f "$KEYSTORE" ]; then
    echo "Found $KEYSTORE but no $PROPS. Create $PROPS by hand (storeFile, storePassword, keyAlias, keyPassword)." >&2
    exit 1
  fi
  PASS=$(python3 -c 'import secrets; print(secrets.token_hex(12))')
  "$KEYTOOL" -genkeypair -v -keystore "$KEYSTORE" -storetype JKS -alias gothermo \
    -keyalg RSA -keysize 2048 -validity 10000 \
    -storepass "$PASS" -keypass "$PASS" \
    -dname "CN=GoThermo, O=GoThermo, C=SK" >/dev/null
  {
    echo "storePassword=$PASS"
    echo "keyPassword=$PASS"
    echo "keyAlias=gothermo"
    echo "storeFile=upload-keystore.jks"
  } > "$PROPS"
  chmod 600 "$PROPS" "$KEYSTORE"
  echo "Made a new signing key. Back up $KEYSTORE and $PROPS now."
fi

PASS=$(grep '^storePassword=' "$PROPS" | cut -d= -f2-)
ALIAS=$(grep '^keyAlias=' "$PROPS" | cut -d= -f2-)
echo
echo "SHA-1 of the release key (add it to the Android client in Google Cloud and to the Firebase app):"
"$KEYTOOL" -list -v -keystore "$KEYSTORE" -alias "$ALIAS" -storepass "$PASS" 2>/dev/null | grep -E 'SHA1|SHA256' || true
echo

flutter pub get
flutter build apk --release "$@"

OUT=build/app/outputs/flutter-apk/app-release.apk
echo
echo "Done: $OUT"
echo "Install it on a connected phone with:  adb install -r $OUT"
