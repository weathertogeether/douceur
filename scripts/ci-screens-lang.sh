#!/bin/bash
# Снимает главные экраны на каждом языке перевода: для ревьюеров-носителей и проверки, что подписи влезают.
# Использование: ci-screens-lang.sh <udid> <path-to-Douceur.app> <out-dir>
set -u
UDID="$1"; APP="$2"; OUT="$3"
BUNDLE=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$APP/Info.plist")
xcrun simctl install "$UDID" "$APP"
shot() {
  local name="$1"; shift
  xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1
  xcrun simctl launch "$UDID" "$BUNDLE" -ui-testing -demo-data -AppleLanguages "($LANG_ID)" -AppleLocale "$LOCALE_ID" "$@" >/dev/null
  sleep "${WAIT:-8}"
  xcrun simctl io "$UDID" screenshot "$OUT/$LANG_ID/$name.png" >/dev/null 2>&1 && echo "ok  $LANG_ID $name" || echo "ERR $LANG_ID $name"
}
for pair in en:en_US es:es_ES de:de_DE fr:fr_FR pt-BR:pt_BR it:it_IT ko:ko_KR ja:ja_JP pl:pl_PL; do
  LANG_ID="${pair%%:*}"; LOCALE_ID="${pair##*:}"
  mkdir -p "$OUT/$LANG_ID"
  shot "01-home"
  shot "02-shelf"        -tab-shelf
  shot "03-collections"  -screen collections
  shot "04-favorites"    -tab-favorites
  shot "05-profile"      -tab-profile
  shot "06-card"         -screen card
  shot "07-add"          -screen add
  shot "08-stats"        -screen stats
  shot "09-pro"          -screen pro
  WAIT=14 shot "10-calendar" -open-calendar
  shot "11-onboarding-1" -show-onboarding -onboarding-page 0
  shot "12-onboarding-2" -show-onboarding -onboarding-page 1
  shot "13-onboarding-6" -show-onboarding -onboarding-page 5
  shot "14-backup"       -tab-profile -open-backup -backup-demo
  shot "15-home-dark"    -appearance dark
done
