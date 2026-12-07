<div align="center">

<img src="docs/logo.png" alt="GoThermo" width="96" height="96">

# GoThermo Mobile

**The team chat in your pocket.**<br>
Channels, threads, voice messages, video circles and calls, for Android and iOS.

[![Release](https://img.shields.io/github/v/release/Maksikos-ctrl/GoThermo-Mobile?style=flat-square&color=7c83ff&label=release)](https://github.com/Maksikos-ctrl/GoThermo-Mobile/releases)
[![Flutter](https://img.shields.io/badge/Flutter-stable-02569B?style=flat-square&logo=flutter&logoColor=white)](https://docs.flutter.dev/get-started/install)
[![Android](https://img.shields.io/badge/Android-7.0%2B-3DDC84?style=flat-square&logo=android&logoColor=white)](#download)
[![Last commit](https://img.shields.io/github/last-commit/Maksikos-ctrl/GoThermo-Mobile?style=flat-square&color=4cc38a)](https://github.com/Maksikos-ctrl/GoThermo-Mobile/commits)

[**Website**](https://maksikos-ctrl.github.io/GoThermo-Mobile/) &nbsp;·&nbsp;
[**Download APK**](https://github.com/Maksikos-ctrl/GoThermo-Mobile/releases/latest/download/GoThermo-android.apk) &nbsp;·&nbsp;
[Releases](https://github.com/Maksikos-ctrl/GoThermo-Mobile/releases) &nbsp;·&nbsp;
[Desktop and server](https://github.com/Maksikos-ctrl/GoThermo)

<br>

<img src="docs/screenshots/01-chats.png" alt="Chats" width="19%">&nbsp;
<img src="docs/screenshots/02-chat.png" alt="Channel" width="19%">&nbsp;
<img src="docs/screenshots/03-voice.png" alt="Voice message" width="19%">&nbsp;
<img src="docs/screenshots/04-circle.png" alt="Video circle" width="19%">&nbsp;
<img src="docs/screenshots/06-call.png" alt="Call" width="19%">

</div>

---

GoThermo Mobile is one more client of the same GoThermo server the web and desktop apps use: same accounts, same `POST /rpc/<Method>` API, same `/ws` live events. It never talks to Postgres or Redis directly. Written in Flutter.

## Download

1. Open the [latest release](https://github.com/Maksikos-ctrl/GoThermo-Mobile/releases/latest) on your phone and download **`GoThermo-android.apk`**.
2. Open the file and allow installing from your browser if Android asks (the app is not in Google Play yet).
3. Sign in. The app starts connected to `https://gothermo-team.duckdns.org`; tap the server name on the sign-in screen to use your own server ([how to run one](https://github.com/Maksikos-ctrl/GoThermo/blob/master/SERVER.md)).

> **Xiaomi, Redmi, Huawei and similar:** allow Autostart and set battery use to "No restrictions" for GoThermo, or notifications may arrive late.

## Features

| | |
|---|---|
| **Chat** | Channels and direct messages, unread badges, online dots, live updates, typing indicator. Markdown, emoji, reactions, edit and delete, GIFs, photos, files, search. |
| **Team tools** | Threads, pins, decisions and tasks, `@mentions` with suggestions, public and private channels, reporting messages to the admins. |
| **Voice and circles** | Voice messages (up to 5 min) and round video messages (up to 60 s) with pause, a seek bar and 1x / 1.5x / 2x speed. Compatible with the web app. |
| **Calls** | 1:1 voice and video over WebRTC with a TURN relay, ring notification when the app is in the background. |
| **Notifications** | Push for messages and calls even when the app is closed (Firebase). Tap to open the channel. |
| **Offline** | A SQLite copy opens chats instantly and keeps the last 200 messages per channel. Messages written offline are sent in order when the server is back. |
| **Look** | Midnight, Graphite, AMOLED, Light or System theme, 6 accent colours, text size. |

Not included yet: push on iOS (needs an Apple developer account and an APNs key in Firebase), group calls, screen share.

<details>
<summary><b>Chat and team tools in detail</b></summary>

- Sign in, create an account (invite code) or continue with Google
- Live updates over WebSocket (auto-reconnect, polling fallback)
- **Threads**: reply to any message; the parent shows the reply count, replies arrive live; long-press a reply to react, copy, edit or delete it
- **Pins**: pin a message to a channel, see all pins from the channel menu
- **Decisions**: mark a message as a decision or a task, tick tasks off, remove them
- **@mentions**: type `@` and pick a name (in chats and in thread replies); real people are highlighted, and messages that mention you stand out
- **Channels**: make a public or private channel from the Channels tab (pick who to invite); leave a private channel, or delete one you made, from the ⋮ menu
- **Report**: long-press someone else's message, Report message, pick a reason; the admins see it in the admin panel
- Themes and text size: Profile, Appearance

</details>

## Voice messages and video circles

With an empty message box the right side shows a camera and a microphone button (the send arrow comes back when you type).

- **Voice message**: tap the microphone. The box turns into a recording bar with delete, the time, pause / resume and send. Up to 5 minutes. Recorded as AAC (`.m4a`).
- **Video circle**: tap the camera. A full-screen round preview with a ring that fills up to 60 seconds, and three buttons: delete, pause / resume, send. Recorded from the front camera as `.mp4`.
- **Playing**: a voice message has play / pause, a bar you can tap or drag to jump anywhere, and a speed button (1x, 1.5x, 2x). A circle plays when you tap it and has the same bar below. Only one plays at a time.

They are ordinary file messages. The kind and the length are in the file name, the same way the web app writes them, so phone and web understand each other and the server needs no change:

```
voice-1733400000-12s.m4a      circle-1733400000-34s.mp4
```

The `camera` package is pinned to 0.10.5+9 (the Camera2 version): newer ones use CameraX, which does not compile with the current Gradle. `record` is 6.x (5.x breaks its Linux part). Android needs API 24 (Android 7) for recording; `python3 tool/patch_platforms.py` raises `minSdk` for you and the microphone / camera permissions are already there. On iOS the usage texts are added by the same script. Voice messages and circles recorded in the browser are `.webm`: Android plays them, iOS cannot yet.

## Build and run

You need [Flutter](https://docs.flutter.dev/get-started/install) (stable), Xcode for iOS and Android Studio / Android SDK for Android.

```bash
git clone https://github.com/Maksikos-ctrl/GoThermo-Mobile.git
cd GoThermo-Mobile
./tool/setup.sh          # creates android/ and ios/, patches them, flutter pub get
flutter analyze && flutter test
flutter run              # simulator or phone (flutter devices lists them)
```

After changing permissions or adding a plugin, run `python3 tool/patch_platforms.py` again. It is safe to repeat: every edit is skipped when it is already there. It sets the Android permissions (internet, microphone, camera, notifications), core library desugaring for notifications, the app name, and the iOS / macOS usage texts and entitlements.

The app starts connected to `https://gothermo-team.duckdns.org`; tap the server name on the sign-in screen to use another server.

<details>
<summary><b>Google sign-in</b></summary>

The phone gets a Google access token and the server's `LoginWithGoogleToken` checks it, so the server's `GOOGLE_CLIENT_ID` (in `.env`) must list **every** client id, comma-separated: web/desktop, Android and iOS.

- **Android**: Google Cloud → Credentials → OAuth client → Android. Package name `com.gothermo.gothermo_mobile` and the SHA-1 of your signing key (debug: `keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android`). Add the release SHA-1 before publishing.
- **iOS**: OAuth client → iOS with the bundle id from Xcode. Run `GOOGLE_IOS_CLIENT_ID=<id> python3 tool/patch_platforms.py` once (adds the URL scheme) and run the app with `--dart-define=GOOGLE_IOS_CLIENT_ID=<id>`.
- Restart the server after changing `.env`.

**Sign up with Google** (Create account tab) makes a new account; **Sign in with Google** only signs into an existing one.

</details>

<details>
<summary><b>Calls and the server</b></summary>

Calls go peer to peer. Across different networks (phone on mobile data, laptop on Wi-Fi) they need a TURN relay, which the server hands out through `GetIceServers`. On the server this means a `coturn` container and, in `.env`, a `TURN_SECRET`. Open these ports in the firewall / AWS security group: UDP and TCP `3478`, UDP `49152-49252`.

</details>

<details>
<summary><b>Notifications and push set-up</b></summary>

**App open or just left.** A system notification appears when a message arrives or a call rings, and goes away when you come back. Messages in the channel you are looking at, your own messages and thread updates stay silent. Android 13+ and iOS ask for permission at launch.

**Going to the background.** For the first 10 seconds the connection stays open and the app shows the notification itself. After that, when push is set up, the app hangs up on the server on purpose, so the server sees the phone as offline and sends a push (a frozen background connection would otherwise swallow messages and calls). It reconnects when you open the app, and never hangs up during a call.

**App closed (push).** The phone registers its Firebase token with the server (`RegisterDevice`), and the server sends a push through Firebase Cloud Messaging when you have no live connection: every message in a direct message or private channel, messages that `@mention` you in a public channel, and incoming calls. Tapping the push opens the channel.

Set-up, once:
1. Firebase console → add an Android app with package `com.gothermo.gothermo_mobile`, download `google-services.json` into `android/app/`, then run `python3 tool/patch_platforms.py` (it adds the Google services plugin to Gradle) and `flutter pub get`.
2. Firebase → Project settings → Service accounts → Generate new private key. Put the file on the server as `secrets/fcm.json` next to `docker-compose.yml` and mount it with `GOTHERMO_FCM_CREDENTIALS=/secrets/fcm.json` (see `SERVER.md`). Keep it out of git.
3. Server: `GOTHERMO_PUSH_PREVIEW=0` keeps message text out of notifications (they say "New message"). With the default, the text passes through Google's servers.

Without `google-services.json` the app builds and works, just without push; a server without the key sends none.

</details>

## Release

The site and the download buttons read the latest GitHub release, so publishing is one command (needs the [GitHub CLI](https://cli.github.com): `brew install gh && gh auth login`):

```bash
bash tool/publish_release.sh "What is new in this version"
```

It builds the signed APK, takes the tag from `version:` in `pubspec.yaml` and attaches the file as `GoThermo-android.apk`. Run it again for the same version to replace the file.

<details>
<summary><b>Signing key and manual release</b></summary>

```bash
bash tool/release_android.sh
```

The first run makes a signing key (`android/upload-keystore.jks`) and `android/key.properties` (both ignored by git), prints the key's SHA-1 and builds `build/app/outputs/flutter-apk/app-release.apk`. **Back up the two key files**: with a different key, phones that already have the app must uninstall it first. For Google sign-in on release builds, add the printed SHA-1 to the Android client in Google Cloud (Credentials) and to the app in Firebase (Project settings → Your apps). Release builds do not shrink code (R8 off) so calls and push keep working.

By hand: `bash tool/release_android.sh`, then attach `build/app/outputs/flutter-apk/app-release.apk` to a GitHub release under the name `GoThermo-android.apk`.

</details>

## Website and screenshots

<https://maksikos-ctrl.github.io/GoThermo-Mobile/> is the one-page site in `docs/` (GitHub Pages: Settings, Pages, branch `master`, folder `/docs`). Its download button asks GitHub for the latest release and links straight to the APK.

Screenshots live in `docs/screenshots/` (`01-chats.png` ... `07-themes.png`). With a phone connected by USB, `bash tool/screenshots.sh` walks you through taking them; the site hides any that are missing.

## How it fits together

```
lib/api/            RPC client, typed calls, WebSocket
lib/models/         User, Channel, Message, Pin, Decision, thread data
lib/state/          AppController (sign-in), ChatController (channels, messages, live events,
                    pins, threads, decisions, outbox), CallController, theme settings
lib/cache/          offline copy (SQLite, keyed per account)
lib/calls/          WebRTC engine and call tones
lib/notifications/  Notifier + NotificationCenter (in the background), PushService + PushRegistrar (closed app)
lib/screens/        login, home, chat, thread, pinned, decisions, search, profile, call
lib/widgets/        avatars, message rows and actions, composer, emoji / GIF pickers, motion
lib/util/           markdown, time formatting, mime types, emoji data
test/               unit tests for the logic, widget tests against a fake server
tool/               setup.sh, patch_platforms.py, release_android.sh, publish_release.sh, screenshots.sh
docs/               the website (GitHub Pages)
```

Anything that needs a plugin sits behind a small interface (`LocalCache`, `Notifier`, `CallEngine`, `GoogleAuth`, `SessionStore`) so the logic is tested with plain fakes.

## Tests

```bash
flutter analyze
flutter test
```

## Security notes

- The session token is kept in the platform secure storage; the offline copy is wiped on sign-out.
- Keep `.env` (Google client ids, `TURN_SECRET`, `DATA_KEY`) out of git, and rotate any secret that was ever pasted in a chat or screenshot.
