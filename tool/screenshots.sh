#!/usr/bin/env bash
# Takes the screenshots for the website and the README from a phone connected with USB debugging.
#
#   bash tool/screenshots.sh
#
# It asks you to open each screen on the phone, then saves docs/screenshots/NN-name.png.
# Tip: sign in with a test account with some messages in it, and turn on demo mode
# (Developer options -> System UI demo mode) or at least hide private notifications.
set -euo pipefail
cd "$(dirname "$0")/.."
command -v adb >/dev/null || { echo "adb not found (it comes with Android Studio platform-tools)" >&2; exit 1; }
adb get-state >/dev/null 2>&1 || { echo "No phone found. Plug it in and allow USB debugging." >&2; exit 1; }
mkdir -p docs/screenshots

shot() {
  read -r -p "Open: $2   then press Enter " _
  adb exec-out screencap -p > "docs/screenshots/$1.png"
  echo "  saved docs/screenshots/$1.png"
}

shot 01-chats  "the list of channels and direct messages"
shot 02-chat   "a channel with a few messages and reactions"
shot 03-voice  "a voice message being recorded (or one that is playing)"
shot 04-circle "the video circle recording screen"
shot 05-thread "a thread"
shot 06-call   "a video call"
shot 07-themes "Profile -> Appearance"
echo "Done. Delete the ones you do not want; the website hides missing ones."
