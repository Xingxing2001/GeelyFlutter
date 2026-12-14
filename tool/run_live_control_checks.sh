#!/bin/bash
# Real vehicle controls. Requires explicit opt-in and an explicit device serial.
# Never omit --keep-app-running: Flutter drive's default teardown uninstalls
# the application, deleting its login session and garage data.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "${LIVE_VEHICLE_CONTROL:-0}" != 1 ] || [ -z "${1:-}" ]; then
  echo 'Usage: LIVE_VEHICLE_CONTROL=1 tool/run_live_control_checks.sh DEVICE [environment|all]'
  exit 1
fi
case "${2:-environment}" in
  environment) ENVIRONMENT_ONLY=true ;;
  all) ENVIRONMENT_ONLY=false ;;
  *) echo 'Choose environment or all'; exit 1 ;;
esac
CONTROL_DEVICE="$1"
CONTROL_ADB="$HOME/Library/Android/sdk/platform-tools/adb"
CONTROL_RELEASE="build/app/outputs/flutter-apk/app-release.apk"
[ -f "$CONTROL_RELEASE" ] || { echo 'Build the normal release APK before running live checks.'; exit 1; }
restore_normal_app() {
  local check_status=$?
  trap - EXIT
  set +e
  "$CONTROL_ADB" -s "$CONTROL_DEVICE" shell am force-stop app.xingyue.xingyue_app
  "$CONTROL_ADB" -s "$CONTROL_DEVICE" install -r "$CONTROL_RELEASE"
  local restore_status=$?
  if [ "$restore_status" = 0 ]; then
    "$CONTROL_ADB" -s "$CONTROL_DEVICE" shell am start -n app.xingyue.xingyue_app/.MainActivity
  else
    echo 'Could not restore the normal APK; install it with adb install -r. Do not uninstall.'
    check_status=1
  fi
  exit "$check_status"
}
trap restore_normal_app EXIT
"$HOME/Library/Developer/flutter/bin/flutter" --no-version-check drive \
  --profile --keep-app-running \
  --driver=test_driver/control_driver.dart \
  --target=integration_test/control_callback_acceptance_test.dart \
  --dart-define=LIVE_VEHICLE_CONTROL=true \
  --dart-define=LIVE_ENVIRONMENT_ONLY="$ENVIRONMENT_ONLY" \
  -d "$CONTROL_DEVICE"
