#!/bin/bash
# Снимает основные экраны Douceur в симуляторе. Использование: ci-screens.sh <udid> <path-to-Douceur.app> <out-dir>
# Тёмная тема включается аргументом `-appearance dark`: это то же значение, что хранит настройка «Оформление».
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
shot "02-polka"                  -tab-shelf
shot "03-podborki"               -screen collections
shot "04-podborka-svetlaya"      -screen collection-light
shot "05-podborka-temnaya"       -screen collection-dark
shot "06-oblozhka-svetlye"       -screen cover-light
shot "07-oblozhka-temnye"        -screen cover-dark
shot "08-lyubimoe"               -tab-favorites
shot "09-profil"                 -tab-profile
shot "10-kartochka"              -screen card
shot "11-dobavlenie"             -screen add
shot "12-statistika"             -screen stats
shot "13-pro"                    -screen pro
shot "14-kalendar"               -open-calendar
# Тёмная тема
shot "15-glavnaya-noch"          -appearance dark
shot "16-polka-noch"             -appearance dark -tab-shelf
shot "17-podborka-noch"          -appearance dark -screen collection-light
shot "18-podborka-temnaya-noch"  -appearance dark -screen collection-dark
# Примерка нейтральной тёмной темы: те же экраны с серым фоном вместо ночной лаванды.
shot "20-glavnaya-grafit"        -appearance dark -dark-graphite
shot "21-polka-grafit"           -appearance dark -dark-graphite -tab-shelf
shot "22-podborka-grafit"        -appearance dark -dark-graphite -screen collection-light
shot "23-profil-grafit"          -appearance dark -dark-graphite -tab-profile
shot "24-profil-noch"            -appearance dark -tab-profile
shot "25-kartochka-grafit"       -appearance dark -dark-graphite -screen card
shot "26-kartochka-noch"         -appearance dark -screen card
# Полка: экран категории
shot "19-polka-kategoriya"       -screen shelf-category
# Спун: все десять настроений
shot "27-spun-galereya"          -screen spoon-gallery
# Примерка 2: нейтральная тёмная тема с каплей лаванды.
shot "28-glavnaya-soft"          -appearance dark -dark-soft
shot "29-polka-soft"             -appearance dark -dark-soft -tab-shelf
shot "30-profil-soft"            -appearance dark -dark-soft -tab-profile
shot "31-kartochka-soft"         -appearance dark -dark-soft -screen card
shot "32-glavnaya-volnuetsya"    -spoon worry
# Спун с предметами: подушка, маски, полотенце, часы
shot "33-spun-dekoracii"         -screen spoon-props
# Ознакомление: пять экранов светлой темы и три тёмной (полка, подборки со звёздами, Pro)
shot "34-oznakomlenie-1-polka"     -show-onboarding -onboarding-page 0
shot "35-oznakomlenie-2-spun"      -show-onboarding -onboarding-page 1
shot "36-oznakomlenie-3-kartochka" -show-onboarding -onboarding-page 2
shot "37-oznakomlenie-4-podborki"  -show-onboarding -onboarding-page 3
shot "38-oznakomlenie-5-pro"       -show-onboarding -onboarding-page 4
shot "39-oznakomlenie-1-noch"      -appearance dark -show-onboarding -onboarding-page 0
shot "40-oznakomlenie-4-noch"      -appearance dark -show-onboarding -onboarding-page 3
shot "41-oznakomlenie-5-noch"      -appearance dark -show-onboarding -onboarding-page 4
# Прежняя «ночная лаванда», только для сравнения с нейтральной.
shot "42-glavnaya-lavanda"       -appearance dark -dark-lavender
shot "43-polka-lavanda"          -appearance dark -dark-lavender -tab-shelf
shot "44-profil-lavanda"         -appearance dark -dark-lavender -tab-profile
shot "45-kartochka-lavanda"      -appearance dark -dark-lavender -screen card
