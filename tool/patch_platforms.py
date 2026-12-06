#!/usr/bin/env python3
"""Small edits to the Android / iOS projects that `flutter create` makes.

Safe to run again: each edit is skipped when it is already there.
  - Android: internet, microphone, camera and audio permissions (calls) and the app name
  - iOS: the name under the icon, photo / camera / microphone texts, and (when the
    GOOGLE_IOS_CLIENT_ID environment variable is set) the Google sign-in URL scheme
"""
import os
import pathlib
import re
import sys

root = pathlib.Path(__file__).resolve().parent.parent


ANDROID_PERMISSIONS = [
    '<uses-permission android:name="android.permission.INTERNET"/>',
    '<uses-permission android:name="android.permission.RECORD_AUDIO"/>',
    '<uses-permission android:name="android.permission.CAMERA"/>',
    '<uses-permission android:name="android.permission.MODIFY_AUDIO_SETTINGS"/>',
    '<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE"/>',
    '<uses-permission android:name="android.permission.CHANGE_NETWORK_STATE"/>',
    '<uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30"/>',
    '<uses-permission android:name="android.permission.BLUETOOTH_CONNECT"/>',
    '<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>',
    '<uses-feature android:name="android.hardware.camera" android:required="false"/>',
    '<uses-feature android:name="android.hardware.microphone" android:required="false"/>',
]


def patch_android(text: str) -> str:
    for line in ANDROID_PERMISSIONS:
        name = re.search(r'android:name="([^"]+)"', line).group(1)
        if f'android:name="{name}"' not in text:
            text = text.replace("<application", line + "\n    <application", 1)
    return re.sub(r'(android:label=")[^"]*(")', r"\1GoThermo\2", text, count=1)


def patch_gradle(text: str) -> str:
    """flutter_local_notifications needs core library desugaring on Android."""
    if "coreLibraryDesugaring" in text:
        return text
    if "compileOptions {" in text:
        flag = "isCoreLibraryDesugaringEnabled = true" if ".kts" in text[:0] or "compileSdk = " in text else "coreLibraryDesugaringEnabled true"
        text = text.replace("compileOptions {", "compileOptions {\n        " + flag, 1)
    dep = 'coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")' if "compileSdk = " in text else "coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'"
    if "dependencies {" in text:
        text = text.replace("dependencies {", "dependencies {\n    " + dep, 1)
    else:
        text += "\ndependencies {\n    " + dep + "\n}\n"
    return text


def patch_signing(text: str) -> str:
    """Signs release builds with android/key.properties (made by tool/release_android.sh).

    Without that file the release build is still signed with the debug key, so nothing breaks.
    R8 shrinking is turned off: it can strip classes the calls and push plugins need.
    """
    if "keystoreProps" in text:
        return text
    kts = "compileSdk = " in text or 'id("com.android.application")' in text
    if kts:
        top = "import java.util.Properties\n\n"
        header = (
            "val keystoreProps = Properties().apply {\n"
            '    val f = rootProject.file("key.properties")\n'
            "    if (f.exists()) f.inputStream().use { load(it) }\n"
            "}\n\n"
        )
        signing = (
            "    signingConfigs {\n"
            '        create("release") {\n'
            '            if (keystoreProps.containsKey("storeFile")) {\n'
            '                keyAlias = keystoreProps["keyAlias"] as String\n'
            '                keyPassword = keystoreProps["keyPassword"] as String\n'
            '                storeFile = rootProject.file(keystoreProps["storeFile"] as String)\n'
            '                storePassword = keystoreProps["storePassword"] as String\n'
            "            }\n"
            "        }\n"
            "    }\n\n"
        )
        use = ('signingConfig = if (keystoreProps.containsKey("storeFile")) signingConfigs.getByName("release") '
               'else signingConfigs.getByName("debug")\n            isMinifyEnabled = false\n            isShrinkResources = false')
        text = re.sub(r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)', lambda m: use, text, count=1)
    else:
        top = ""
        header = (
            "def keystoreProps = new Properties()\n"
            'def keystoreFile = rootProject.file("key.properties")\n'
            "if (keystoreFile.exists()) { keystoreFile.withInputStream { keystoreProps.load(it) } }\n\n"
        )
        signing = (
            "    signingConfigs {\n"
            "        release {\n"
            "            if (keystoreProps['storeFile']) {\n"
            "                keyAlias keystoreProps['keyAlias']\n"
            "                keyPassword keystoreProps['keyPassword']\n"
            "                storeFile rootProject.file(keystoreProps['storeFile'])\n"
            "                storePassword keystoreProps['storePassword']\n"
            "            }\n"
            "        }\n"
            "    }\n\n"
        )
        use = ("signingConfig keystoreProps['storeFile'] ? signingConfigs.release : signingConfigs.debug\n"
               "            minifyEnabled false\n            shrinkResources false")
        text = re.sub(r'signingConfig\s+signingConfigs\.debug', lambda m: use, text, count=1)
    if "buildTypes {" not in text:
        return text
    text = text.replace("    buildTypes {", signing + "    buildTypes {", 1)
    # Gradle wants the plugins block first, so the helper goes right after it.
    m = re.search(r"^plugins \{.*?^\}\n", text, re.M | re.S)
    if not m:
        return text
    return top + text[: m.end()] + "\n" + header + text[m.end():]


MIN_SDK = 24


def patch_min_sdk(text: str) -> str:
    """Recording voice messages and circles (record, camera) needs Android 7.0 (API 24)."""
    if f"maxOf(flutter.minSdkVersion, {MIN_SDK})" in text or f"Math.max(flutter.minSdkVersion, {MIN_SDK})" in text:
        return text
    def raise_literal(m):
        return m.group(0) if int(m.group(2)) >= MIN_SDK else f"{m.group(1)}{MIN_SDK}"

    text = re.sub(r"(minSdk(?:Version)?\s*=?\s*)(\d+)", raise_literal, text, count=1)
    kts = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", f"minSdk = maxOf(flutter.minSdkVersion, {MIN_SDK})", text, count=1)
    if kts != text:
        return kts
    return re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", f"minSdkVersion Math.max(flutter.minSdkVersion, {MIN_SDK})", text, count=1)


GMS_VERSION = "4.4.2"


def patch_settings_gradle(text: str) -> str:
    """Declares the Google services plugin (needed for push) in the plugins block."""
    if "com.google.gms.google-services" in text:
        return text
    kts = 'id("com.android.application")' in text
    line = (f'id("com.google.gms.google-services") version "{GMS_VERSION}" apply false'
            if kts else f'id "com.google.gms.google-services" version "{GMS_VERSION}" apply false')
    anchor = re.search(r'^([ \t]*)id\(?\s*"com\.android\.application"[^\n]*$', text, re.M)
    if not anchor:
        print("  ! could not find the plugins block in settings.gradle; add the Google services plugin by hand")
        return text
    return text[: anchor.end()] + "\n" + anchor.group(1) + line + text[anchor.end():]


def patch_app_gradle_plugin(text: str) -> str:
    if "com.google.gms.google-services" in text:
        return text
    kts = 'id("com.android.application")' in text
    line = 'id("com.google.gms.google-services")' if kts else 'id "com.google.gms.google-services"'
    anchor = re.search(r'^([ \t]*)id\(?\s*"com\.android\.application"[^\n]*$', text, re.M)
    if not anchor:
        print("  ! could not find the plugins block in app/build.gradle; add the Google services plugin by hand")
        return text
    return text[: anchor.end()] + "\n" + anchor.group(1) + line + text[anchor.end():]


def add_key(text: str, key: str, value_xml: str) -> str:
    if f"<key>{key}</key>" in text:
        return text
    return text.replace("</dict>\n</plist>", f"\t<key>{key}</key>\n\t{value_xml}\n</dict>\n</plist>", 1)


def patch_ios(text: str) -> str:
    text = re.sub(
        r"(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)",
        r"\1GoThermo\2",
        text,
        count=1,
    )
    text = add_key(text, "NSPhotoLibraryUsageDescription",
                   "<string>Choose pictures to send and to use as your profile picture.</string>")
    text = add_key(text, "NSCameraUsageDescription",
                   "<string>Take a photo, record a video message, or show yourself in a video call.</string>")
    text = add_key(text, "NSMicrophoneUsageDescription",
                   "<string>The microphone is used for calls, voice messages and video messages.</string>")
    client = os.environ.get("GOOGLE_IOS_CLIENT_ID", "").strip()
    if client.endswith(".apps.googleusercontent.com") and "GIDClientID" not in text:
        reversed_id = "com.googleusercontent.apps." + client[: -len(".apps.googleusercontent.com")]
        text = add_key(text, "GIDClientID", f"<string>{client}</string>")
        text = add_key(
            text,
            "CFBundleURLTypes",
            "<array><dict><key>CFBundleURLSchemes</key><array>"
            f"<string>{reversed_id}</string></array></dict></array>",
        )
    return text


def edit(path: pathlib.Path, fn) -> None:
    if not path.exists():
        print(f"skip (not found): {path}")
        return
    old = path.read_text(encoding="utf-8")
    new = fn(old)
    if new != old:
        path.write_text(new, encoding="utf-8")
        print(f"patched: {path.relative_to(root)}")
    else:
        print(f"already fine: {path.relative_to(root)}")


MAC_ENTITLEMENTS = [
    "com.apple.security.network.client",
    "com.apple.security.device.audio-input",
    "com.apple.security.device.camera",
]


def patch_macos_entitlements(text: str) -> str:
    for key in MAC_ENTITLEMENTS:
        if f"<key>{key}</key>" not in text:
            text = text.replace("</dict>\n</plist>", f"\t<key>{key}</key>\n\t<true/>\n</dict>\n</plist>", 1)
    return text


def patch_macos_info(text: str) -> str:
    text = add_key(text, "NSMicrophoneUsageDescription",
                   "<string>The microphone is used for voice and video calls.</string>")
    return add_key(text, "NSCameraUsageDescription",
                   "<string>The camera is used for video calls.</string>")


if __name__ == "__main__":
    edit(root / "android/app/src/main/AndroidManifest.xml", patch_android)
    for name in ("build.gradle.kts", "build.gradle"):
        if (root / "android/app" / name).exists():
            edit(root / "android/app" / name, patch_gradle)
            edit(root / "android/app" / name, patch_signing)
            edit(root / "android/app" / name, patch_min_sdk)
            if (root / "android/app/google-services.json").exists():
                edit(root / "android/app" / name, patch_app_gradle_plugin)
            break
    if (root / "android/app/google-services.json").exists():
        for name in ("settings.gradle.kts", "settings.gradle"):
            if (root / "android" / name).exists():
                edit(root / "android" / name, patch_settings_gradle)
                break
    else:
        print("note: android/app/google-services.json not found, so push notifications stay off")
    edit(root / "ios/Runner/Info.plist", patch_ios)
    edit(root / "macos/Runner/DebugProfile.entitlements", patch_macos_entitlements)
    edit(root / "macos/Runner/Release.entitlements", patch_macos_entitlements)
    edit(root / "macos/Runner/Info.plist", patch_macos_info)
    sys.exit(0)
