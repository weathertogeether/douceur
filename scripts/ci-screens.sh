#!/bin/bash
# Снимает основные экраны Douceur в симуляторе. Использование: ci-screens.sh <udid> <path-to-Douceur.app> <out-dir>
set -u
UDID="$1"; APP="$2"; OUT="$3"
BUNDLE=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$APP/Info.plist")
mkdir -p "$OUT"
xcrun simctl install "$UDID" "$APP"
shot() {
  local name="$1"; shift
  xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1
  xcrun simctl launch "$UDID" "$BUNDLE" -ui-testing -demo-data "$@" >/dev/null
  sleep 9
  xcrun simctl io "$UDID" screenshot "$OUT/$name.png" >/dev/null 2>&1 && echo "ok  $name" || echo "ERR $name"
}
shot "01-glavnaya"
shot "02-polka"        -tab-shelf
shot "03-brendy"       -tab-brands
shot "04-lyubimoe"     -tab-favorites
shot "05-razdel"       -screen section
shot "06-kartochka"    -screen card
shot "07-sroki"        -screen expiry
shot "08-dobavlenie"   -screen add
shot "09-statistika"   -screen stats
shot "10-pro"          -screen pro
shot "11-kalendar"     -open-calendar
shot "12-postavka"     -screen shipment
