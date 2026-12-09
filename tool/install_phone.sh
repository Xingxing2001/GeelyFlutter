#!/bin/bash
# Build the release APK and install it on a phone over wireless debugging.
# Installs over the existing app (login kept); never uninstalls.
# Usage: install_phone.sh [IP:port]   (port from the Wireless debugging screen)
set -euo pipefail
cd "$(dirname "$0")/.."
ADB="$HOME/Library/Android/sdk/platform-tools/adb"
FLUTTER="$HOME/Library/Developer/flutter/bin/flutter"
APP=app.xingyue.xingyue_app

# Wireless phones only: no emulators, no USB.
wireless() { "$ADB" devices | awk '$2=="device" && $1 !~ /^(emulator-|127\.|localhost)/ && ($1 ~ /:[0-9]+$/ || $1 ~ /_adb-tls-connect/) {print $1}'; }

"$ADB" start-server >/dev/null 2>&1
if [ $# -ge 1 ]; then
  "$ADB" connect "$1" || true
  FOUND="$(wireless | grep -Fx "$1" || true)"
else
  FOUND="$(wireless)"
  if [ -z "$FOUND" ]; then
    echo "正在查找手机…"
    sleep 3
    for a in $("$ADB" mdns services 2>/dev/null | awk '/_adb-tls-connect/ {print $NF}'); do
      "$ADB" connect "$a" >/dev/null 2>&1 || true
    done
    FOUND="$(wireless)"
  fi
fi

# One phone may be listed twice (address and mDNS name).
DEV=""; SEEN=""
for d in $FOUND; do
  id="$("$ADB" -s "$d" shell getprop ro.serialno </dev/null 2>/dev/null | tr -d '\r' || true)"
  [ -n "$id" ] || continue
  if [ -z "$SEEN" ]; then SEEN="$id"; DEV="$d"
  elif [ "$SEEN" != "$id" ]; then
    echo "发现多台手机，请指定其中一台："; echo "$FOUND"
    echo "用法：bash tool/install_phone.sh IP:端口"; exit 1
  fi
done
if [ -z "$DEV" ]; then
  echo "没有连上手机。请确认手机和 Mac 在同一 Wi-Fi，打开 开发者选项 > 无线调试，"
  echo "然后运行：bash tool/install_phone.sh 手机上显示的IP:端口"
  echo "如果从未配对：手机点“使用配对码配对设备”，先运行：$ADB pair 配对IP:配对端口"
  exit 1
fi
echo "手机：$("$ADB" -s "$DEV" shell getprop ro.product.model </dev/null | tr -d '\r') (${DEV})"

"$FLUTTER" pub get
"$FLUTTER" build apk --release --target-platform android-arm64
"$ADB" -s "$DEV" install -r build/app/outputs/flutter-apk/app-release.apk
"$ADB" -s "$DEV" shell dumpsys package "$APP" </dev/null | grep -m1 versionName || true
"$ADB" -s "$DEV" shell am start -n "$APP/.MainActivity" </dev/null
echo "已安装到手机并打开。"
