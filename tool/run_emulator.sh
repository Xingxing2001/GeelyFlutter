#!/bin/bash
# Build the release APK, start an emulator if needed, install over the
# existing app (login is kept; never uninstalls) and open it.
set -euo pipefail
cd "$(dirname "$0")/.."
SDK="$HOME/Library/Android/sdk"
FLUTTER="$HOME/Library/Developer/flutter/bin/flutter"
ADB="$SDK/platform-tools/adb"
APP=app.xingyue.xingyue_app

"$FLUTTER" pub get
"$FLUTTER" build apk --release --target-platform android-arm64

# Only emulators are targeted, never a connected phone.
find_emulator() { "$ADB" devices | awk '/^emulator-.*[[:space:]]device$/ && !d {print $1; d=1}'; }
DEV="$(find_emulator)"
if [ -z "$DEV" ]; then
  AVD="$("$SDK/emulator/emulator" -list-avds | awk '/^[A-Za-z0-9._-]+$/ && !d {print; d=1}')"
  [ -n "$AVD" ] || { echo "没有找到安卓模拟器，请先在 Android Studio 创建一个。"; exit 1; }
  echo "启动模拟器 $AVD"
  nohup "$SDK/emulator/emulator" -avd "$AVD" >/dev/null 2>&1 &
  for _ in $(seq 90); do
    DEV="$(find_emulator)"
    [ -n "$DEV" ] && break
    sleep 2
  done
fi
[ -n "$DEV" ] || { echo "模拟器启动超时，请手动打开后重试。"; exit 1; }
for _ in $(seq 90); do
  [ "$("$ADB" -s "$DEV" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break
  sleep 2
done

"$ADB" -s "$DEV" install -r build/app/outputs/flutter-apk/app-release.apk
"$ADB" -s "$DEV" shell am force-stop "$APP"
"$ADB" -s "$DEV" shell am start -n "$APP/.MainActivity"
echo "已安装并打开。"
