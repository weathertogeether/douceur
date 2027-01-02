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
  xcrun simctl launch "$UDID" "$BUNDLE" -ui-testing -demo-data -AppleLanguages "(${APP_LANG:-ru})" -AppleLocale "${APP_LOCALE:-ru_RU}" "$@" >/dev/null
  sleep "${WAIT:-9}"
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
WAIT=16 shot "14-kalendar"       -open-calendar
# Тёмная тема
shot "15-glavnaya-noch"          -appearance dark
shot "16-polka-noch"             -appearance dark -tab-shelf
shot "66-lyubimoe-noch"          -appearance dark -tab-favorites
shot "fav-a-den"  -tab-favorites -fav-bg a
shot "fav-a-noch"  -appearance dark -tab-favorites -fav-bg a
shot "fav-b-den"  -tab-favorites -fav-bg b
shot "fav-b-noch"  -appearance dark -tab-favorites -fav-bg b
shot "fav-c-den"  -tab-favorites -fav-bg c
shot "fav-c-noch"  -appearance dark -tab-favorites -fav-bg c
shot "67-kopiya-icloud"          -tab-profile -open-backup -backup-demo
shot "68-polka-vernulas"         -just-restored
shot "17-podborka-noch"          -appearance dark -screen collection-light
shot "18-podborka-temnaya-noch"  -appearance dark -screen collection-dark
shot "24-profil-noch"            -appearance dark -tab-profile
shot "26-kartochka-noch"         -appearance dark -screen card
# Полка: экран категории
shot "19-polka-kategoriya"       -screen shelf-category
# Спун: все десять настроений
shot "27-spun-galereya"          -screen spoon-gallery
shot "32-glavnaya-volnuetsya"    -spoon worry
# Спун с предметами: подушка, маски, полотенце, часы
shot "33-spun-dekoracii"         -screen spoon-props
# Знакомство: шесть экранов, всегда светлые, даже если в приложении тёмная тема
shot "34-oznakomlenie-1-polka"     -show-onboarding -onboarding-page 0
shot "35-oznakomlenie-2-spun"      -show-onboarding -onboarding-page 1
shot "36-oznakomlenie-3-kartochka" -show-onboarding -onboarding-page 2
shot "37-oznakomlenie-4-foto"      -show-onboarding -onboarding-page 3
shot "38-oznakomlenie-5-podborki"  -show-onboarding -onboarding-page 4
shot "39-oznakomlenie-6-pro"       -show-onboarding -onboarding-page 5
shot "40-oznakomlenie-iz-nochi"    -appearance dark -show-onboarding -onboarding-page 1
# Тёмная тема: статистика и календарь
shot "46-statistika-noch"        -appearance dark -screen stats
shot "50-pro-noch"               -appearance dark -screen pro
shot "51-oblozhka-temnye-noch"   -appearance dark -screen cover-dark
shot "52-sroki-noch"             -appearance dark -screen expiry
shot "53-dobavlenie-noch"        -appearance dark -screen add
shot "47-kalendar-noch"          -appearance dark -open-calendar
# Напоминания без Pro: замок и кнопка
shot "48-napominaniya-bez-pro"      -free -screen notifications
shot "49-napominaniya-bez-pro-noch" -appearance dark -free -screen notifications
# Без Pro: типы, где уже 5 средств, неактивны
shot "54-vybor-tipa-bez-pro"        -free -screen add-serum
shot "55-vybor-tipa-bez-pro-noch"   -appearance dark -free -screen add-serum
# Фото: лист снизу и строка в «Изменить»; сроки с просроченным наверху
shot "56-foto-menu"                 -screen card -card-photo-menu
shot "57-foto-menu-noch"            -appearance dark -screen card -card-photo-menu
shot "58-izmenit"                   -screen card -card-edit
shot "59-sroki"                     -screen expiry
# Поздравление со Спуном и отметка прошедшего дня
WAIT=4 shot "60-pozdravlenie"        -demo-celebration
WAIT=4 shot "61-pozdravlenie-noch"   -appearance dark -demo-celebration
WAIT=16 shot "62-kalendar-proshloe"  -open-calendar -calendar-day -2 -calendar-scroll
shot "63-chto-novogo"                -whats-new
shot "64-chto-novogo-noch"           -appearance dark -whats-new
shot "65-iz-magazina"                -screen add -add-shop

# Запуск как у пользователя: сборка с правами (iCloud, общая папка) и базой на диске.
# Ловит вылет при открытии базы, которого не видно с `-ui-testing` и без подписи.
xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1
PID=$(xcrun simctl launch "$UDID" "$BUNDLE" | awk '{print $NF}')
sleep 12
if kill -0 "$PID" 2>/dev/null; then
  xcrun simctl io "$UDID" screenshot "$OUT/99-zapusk-s-bazoy.png" >/dev/null 2>&1
  echo "ok  99-zapusk-s-bazoy"
else
  echo "ERR приложение упало при обычном запуске (pid $PID)"
  exit 1
fi
